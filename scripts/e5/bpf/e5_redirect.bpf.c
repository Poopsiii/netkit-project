// SPDX-License-Identifier: GPL-2.0
/*
 * E5 第二階段：跨 VM 流量用 BPF 直接轉送，跳過 root namespace 的路由。
 *
 * 收包（兩種模式相同）：
 *   nic_ingress       掛在實驗網卡的 tcx ingress。目的地是本機 namespace（cfg.local_net）
 *                     的封包，用 bpf_redirect_peer 直接送進 namespace 內的 e5c。
 * 發包（擇一）：
 *   netkit_peer       掛在 netkit 的 peer（e5c）。封包離開 namespace 時在 netkit_xmit 內執行，
 *                     用 bpf_redirect_neigh 直接交給實驗網卡，不經過 per-CPU backlog。
 *   veth_host_ingress 掛在 veth host 端（e5h）的 tcx ingress。veth 必須先經過 backlog
 *                     才會到這裡，之後同樣用 bpf_redirect_neigh 交給實驗網卡。
 *                     這與 Cilium 在 veth 模式下的做法相同，是 netkit 的對照組。
 *
 * 不符合條件的封包（ARP、其他目的地）回傳 -1（TCX_NEXT／NETKIT_NEXT），走原本的路徑。
 * e5_stats 記錄每條路徑的封包數，用 e5_bpf stats 讀取，用來確認封包真的走 BPF。
 */
#include <linux/bpf.h>
#include <linux/if_ether.h>
#include <linux/ip.h>
#include <bpf/bpf_helpers.h>
#include <bpf/bpf_endian.h>

#define ACT_NEXT (-1)

/* 由 e5_bpf 在載入前寫入，欄位順序必須與 e5_bpf.c 相同 */
struct e5_cfg {
	__u32 nic_ifindex;  /* 實驗網卡 */
	__u32 host_ifindex; /* e5h：veth host 端或 netkit primary */
	__u32 local_net;    /* 本機 namespace 網段，網路位元組順序，/24 */
	__u32 peer_net;     /* 另一台 VM 的 namespace 網段 */
};
const volatile struct e5_cfg cfg = {};

enum { ST_NIC_TO_NS, ST_NIC_PASS, ST_NS_TO_NIC, ST_NS_PASS, ST_MAX };

struct {
	__uint(type, BPF_MAP_TYPE_PERCPU_ARRAY);
	__uint(max_entries, ST_MAX);
	__type(key, __u32);
	__type(value, __u64);
} e5_stats SEC(".maps");

static __always_inline void count(__u32 key)
{
	__u64 *v = bpf_map_lookup_elem(&e5_stats, &key);

	if (v)
		(*v)++;
}

/* IPv4 封包且目的地在 net/24 時回傳 1 */
static __always_inline int dst_in(struct __sk_buff *skb, __u32 net)
{
	void *data = (void *)(long)skb->data;
	void *end = (void *)(long)skb->data_end;
	struct iphdr *ip = data + sizeof(struct ethhdr);

	if (skb->protocol != bpf_htons(ETH_P_IP) || (void *)(ip + 1) > end)
		return 0;
	return (ip->daddr & bpf_htonl(0xffffff00)) == net;
}

SEC("tcx/ingress")
int nic_ingress(struct __sk_buff *skb)
{
	if (!dst_in(skb, cfg.local_net)) {
		count(ST_NIC_PASS);
		return ACT_NEXT;
	}
	count(ST_NIC_TO_NS);
	return bpf_redirect_peer(cfg.host_ifindex, 0);
}

static __always_inline int to_nic(struct __sk_buff *skb)
{
	if (!dst_in(skb, cfg.peer_net)) {
		count(ST_NS_PASS);
		return ACT_NEXT;
	}
	count(ST_NS_TO_NIC);
	return bpf_redirect_neigh(cfg.nic_ifindex, NULL, 0, 0);
}

SEC("netkit/peer")
int netkit_peer(struct __sk_buff *skb)
{
	return to_nic(skb);
}

SEC("tcx/ingress")
int veth_host_ingress(struct __sk_buff *skb)
{
	return to_nic(skb);
}

char LICENSE[] SEC("license") = "GPL";
