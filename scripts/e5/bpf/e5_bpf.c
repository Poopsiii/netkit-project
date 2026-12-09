// SPDX-License-Identifier: GPL-2.0
/*
 * E5 第二階段的 BPF 載入程式（libbpf 1.3+）。
 *
 * 用法（需 root，一般由 setup_e5.sh 呼叫）：
 *   e5_bpf attach OBJ veth|netkit NIC HOSTDEV LOCAL_NET PEER_NET
 *   e5_bpf stats
 *
 * attach 會把程式掛上並把 link 釘在 /sys/fs/bpf/e5，程式結束後仍然有效；
 * 移除時刪掉該目錄即可（rm -rf /sys/fs/bpf/e5），setup_e5.sh down 會做。
 *   nic_ingress       → NIC 的 tcx ingress
 *   netkit_peer       → netkit peer（以 primary HOSTDEV 的 ifindex 掛 BPF_NETKIT_PEER）
 *   veth_host_ingress → veth host 端 HOSTDEV 的 tcx ingress
 */
#include <arpa/inet.h>
#include <errno.h>
#include <net/if.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>
#include <bpf/bpf.h>
#include <bpf/libbpf.h>

#define PIN_DIR "/sys/fs/bpf/e5"

/* 與 e5_redirect.bpf.c 的 struct e5_cfg 相同 */
struct e5_cfg {
	__u32 nic_ifindex;
	__u32 host_ifindex;
	__u32 local_net;
	__u32 peer_net;
};

static const char *stat_names[] = {
	"網卡 → namespace（redirect_peer）",
	"網卡 放行（非本機 namespace）",
	"namespace → 網卡（redirect_neigh）",
	"namespace 出口 放行",
};

static void die(const char *what)
{
	fprintf(stderr, "%s 失敗：%s\n", what, strerror(errno));
	exit(1);
}

static int usage(void)
{
	fprintf(stderr, "用法：e5_bpf attach OBJ veth|netkit NIC HOSTDEV LOCAL_NET PEER_NET\n"
			"      e5_bpf stats\n");
	return 2;
}

static __u32 ifindex_of(const char *name)
{
	__u32 i = if_nametoindex(name);

	if (!i) {
		fprintf(stderr, "找不到介面 %s\n", name);
		exit(1);
	}
	return i;
}

static __u32 net24(const char *s)
{
	struct in_addr a;

	if (inet_pton(AF_INET, s, &a) != 1) {
		fprintf(stderr, "不是 IPv4 位址：%s\n", s);
		exit(1);
	}
	return a.s_addr & htonl(0xffffff00);
}

static struct bpf_program *prog(struct bpf_object *obj, const char *name)
{
	struct bpf_program *p = bpf_object__find_program_by_name(obj, name);

	if (!p) {
		fprintf(stderr, "物件檔中沒有程式 %s\n", name);
		exit(1);
	}
	return p;
}

static void pin_link(struct bpf_link *link, const char *name)
{
	char path[128];

	if (!link)
		die(name);
	snprintf(path, sizeof(path), PIN_DIR "/%s", name);
	if (bpf_link__pin(link, path))
		die(path);
	printf("已掛載 %s → %s\n", name, path);
}

static int attach(int argc, char **argv)
{
	struct bpf_map *map, *rodata = NULL;
	struct bpf_object *obj;
	struct e5_cfg cfg;
	int netkit;

	if (argc != 8)
		return usage();
	netkit = !strcmp(argv[3], "netkit");
	if (!netkit && strcmp(argv[3], "veth"))
		return usage();
	cfg.nic_ifindex = ifindex_of(argv[4]);
	cfg.host_ifindex = ifindex_of(argv[5]);
	cfg.local_net = net24(argv[6]);
	cfg.peer_net = net24(argv[7]);

	if (access(PIN_DIR, F_OK) == 0) {
		fprintf(stderr, PIN_DIR " 已存在，請先執行 setup_e5.sh NODE down\n");
		return 1;
	}

	obj = bpf_object__open_file(argv[2], NULL);
	if (!obj)
		die(argv[2]);
	bpf_object__for_each_map(map, obj)
		if (bpf_map__is_internal(map) && strstr(bpf_map__name(map), ".rodata"))
			rodata = map;
	if (!rodata || bpf_map__set_initial_value(rodata, &cfg, sizeof(cfg)))
		die("寫入設定（.rodata）");
	/* 只載入這個模式用得到的發包程式 */
	bpf_program__set_autoload(prog(obj, netkit ? "veth_host_ingress" : "netkit_peer"), false);
	if (bpf_object__load(obj))
		die("載入 BPF 物件");

	if (mkdir(PIN_DIR, 0700))
		die("建立 " PIN_DIR);
	pin_link(bpf_program__attach_tcx(prog(obj, "nic_ingress"), cfg.nic_ifindex, NULL),
		 "nic_ingress");
	if (netkit)
		pin_link(bpf_program__attach_netkit(prog(obj, "netkit_peer"), cfg.host_ifindex, NULL),
			 "netkit_peer");
	else
		pin_link(bpf_program__attach_tcx(prog(obj, "veth_host_ingress"), cfg.host_ifindex, NULL),
			 "veth_host_ingress");
	if (bpf_map__pin(bpf_object__find_map_by_name(obj, "e5_stats"), PIN_DIR "/stats"))
		die("釘選 e5_stats");
	return 0;
}

static int stats(void)
{
	int fd = bpf_obj_get(PIN_DIR "/stats");
	int ncpu = libbpf_num_possible_cpus();
	__u64 *vals;
	__u32 k;

	if (fd < 0)
		die("讀取 " PIN_DIR "/stats（BPF 是否已掛上？）");
	if (ncpu <= 0 || !(vals = calloc(ncpu, sizeof(*vals))))
		die("配置記憶體");
	for (k = 0; k < sizeof(stat_names) / sizeof(stat_names[0]); k++) {
		__u64 sum = 0;
		int i;

		if (bpf_map_lookup_elem(fd, &k, vals))
			die("讀取計數");
		for (i = 0; i < ncpu; i++)
			sum += vals[i];
		printf("%-40s %llu\n", stat_names[k], (unsigned long long)sum);
	}
	free(vals);
	return 0;
}

int main(int argc, char **argv)
{
	if (argc >= 2 && !strcmp(argv[1], "attach"))
		return attach(argc, argv);
	if (argc == 2 && !strcmp(argv[1], "stats"))
		return stats();
	return usage();
}
