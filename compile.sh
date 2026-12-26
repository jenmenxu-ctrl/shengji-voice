#!/bin/zsh
set -e
cd /Users/ovo/Desktop/ChatGPT/软件与网页/声迹
/usr/bin/timeout 115 swiftc -swift-version 5 State.swift Views.swift Pulse.swift Studio.swift main.swift -o "$1"
test -x "$1"
