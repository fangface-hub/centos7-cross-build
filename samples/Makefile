TOOLCHAIN ?= $(abspath ../out/toolchain)
CROSS_COMPILE ?= $(TOOLCHAIN)/bin/x86_64-centos7-linux-gnu-
SYSROOT ?= $(TOOLCHAIN)/x86_64-centos7-linux-gnu/sysroot

CC  := $(CROSS_COMPILE)gcc
CXX := $(CROSS_COMPILE)g++

CFLAGS   += --sysroot=$(SYSROOT)
CXXFLAGS += --sysroot=$(SYSROOT)
LDFLAGS  += --sysroot=$(SYSROOT) -static-libstdc++ -static-libgcc

all: hello

hello: hello.cpp
	$(CXX) $(CXXFLAGS) $(LDFLAGS) -o $@ $<

check: hello
	file hello
	readelf -l hello | grep interpreter
	objdump -T hello | grep -oE 'GLIBC(XX)?_[0-9.]+' | sort -uV

clean:
	rm -f hello
