# E5 第二階段 BPF：在 VM 上以一般使用者執行 make（不要用 sudo，避免產生 root 擁有的檔案）
ARCH_INC := /usr/include/$(shell uname -m)-linux-gnu

all: e5_redirect.bpf.o e5_bpf

e5_redirect.bpf.o: e5_redirect.bpf.c
	clang -O2 -g -Wall -target bpf -I$(ARCH_INC) -c $< -o $@

e5_bpf: e5_bpf.c
	cc -O2 -Wall -o $@ $< -lbpf

clean:
	rm -f e5_redirect.bpf.o e5_bpf

.PHONY: all clean
