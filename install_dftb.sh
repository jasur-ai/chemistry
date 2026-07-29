#!/bin/bash
LINK="https://github.com"
LINK="$LINK/plus/releases/download/24.1/dftbplus-24.1.x86_64-linux.tar.xz"
curl -LO "$LINK"
tar -xf dftbplus-24.1.x86_64-linux.tar.xz
sudo cp dftbplus-24.1.x86_64-linux/bin/* /usr/local/bin/
dftb+ --version
