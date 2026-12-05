# syntax=docker/dockerfile:1
FROM rockylinux:8

ARG CROSSTOOL_NG_VERSION=1.25.0
ENV TOOLCHAIN_PREFIX=/opt/x86_64-centos7-linux-gnu
ENV PATH=${TOOLCHAIN_PREFIX}/bin:${PATH}

RUN set -eux; \
    dnf -y install dnf-plugins-core epel-release; \
    dnf config-manager --set-enabled powertools; \
    dnf -y install \
      gcc gcc-c++ make bison flex texinfo help2man \
      gmp-devel mpfr-devel libmpc-devel \
      git curl wget tar xz bzip2 unzip \
      file patch perl python3 python3-devel rsync \
      ncurses-devel libtool automake autoconf gperf \
      findutils diffutils which; \
    dnf clean all

WORKDIR /build

RUN set -eux; \
    ct_tar="crosstool-ng-${CROSSTOOL_NG_VERSION}.tar.xz"; \
    curl -fsSL --connect-timeout 20 "http://crosstool-ng.org/download/crosstool-ng/${ct_tar}" -o "${ct_tar}" \
      || curl -fsSL "https://github.com/crosstool-ng/crosstool-ng/releases/download/crosstool-ng-${CROSSTOOL_NG_VERSION}/${ct_tar}" -o "${ct_tar}"; \
    tar xJf "${ct_tar}"; rm -f "${ct_tar}"; \
    cd "crosstool-ng-${CROSSTOOL_NG_VERSION}"; \
    ./configure --prefix=/usr/local; \
    make -j"$(nproc)"; \
    make install

COPY crosstool-ng.config /build/crosstool-ng.config

# root 実行は config 側の CT_ALLOW_BUILD_AS_ROOT(_SURE) で許可している
RUN set -eux; \
    mkdir -p /build/ct-ng-work; \
    cd /build/ct-ng-work; \
    cp /build/crosstool-ng.config defconfig; \
    DEFCONFIG=defconfig ct-ng defconfig; \
    test "$(ct-ng show-tuple)" = x86_64-centos7-linux-gnu; \
    for setting in \
      'CT_EXPERIMENTAL=y' \
      'CT_ALLOW_BUILD_AS_ROOT=y' \
      'CT_ALLOW_BUILD_AS_ROOT_SURE=y' \
      'CT_KERNEL_LINUX=y' \
      'CT_LINUX_V_3_10=y' \
      'CT_BINUTILS_V_2_26=y' \
      'CT_LIBC_GLIBC=y' \
      'CT_GLIBC_V_2_17=y' \
      'CT_ZLIB_VERSION="1.2.12"' \
      'CT_GCC_V_4_9=y' \
      'CT_CC_LANG_CXX=y'; do \
        grep -Fx "$setting" .config; \
    done; \
    mkdir -p /root/src; \
    curl -fL --retry 3 -o /root/src/zlib-1.2.12.tar.gz \
      https://www.zlib.net/fossils/zlib-1.2.12.tar.gz; \
    echo 'cc2366fa45d5dfee1f983c8c51515e0cff959b61471e2e8d24350dea22d3f6fcc50723615a911b046ffc95f51ba337d39ae402131a55e6d1541d3b095d6c0a14  /root/src/zlib-1.2.12.tar.gz' \
      | sha512sum -c -; \
    if ct-ng build; then :; else \
      status=$?; \
      if [ -f build.log ]; then tail -n 100 build.log; fi; \
      exit "$status"; \
    fi; \
    cd /; \
    rm -rf /build/crosstool-ng-* /build/ct-ng-work /root/src

# 検証
RUN set -eux; \
    x86_64-centos7-linux-gnu-gcc --version; \
    x86_64-centos7-linux-gnu-g++ --version; \
    x86_64-centos7-linux-gnu-gcc -print-sysroot

WORKDIR /work
