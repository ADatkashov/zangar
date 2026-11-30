#!/bin/sh
set -eu
cd "$(dirname "$0")"

classes=$(mktemp -d)
trap 'rm -rf "$classes"' EXIT
mkdir -p build
java -m jdk.compiler/com.sun.tools.javac.Main -source 21 -target 21 -d "$classes" src/Main.java
java -m jdk.jartool/sun.tools.jar.Main --create --file build/service.jar --main-class Main -C "$classes" .
