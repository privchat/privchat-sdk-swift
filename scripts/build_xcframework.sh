#!/usr/bin/env bash
# Build privchat-ffi XCFramework for iOS (device + simulator)
# 在 privchat-sdk-swift 目录或 scripts 目录执行

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SDK_SWIFT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
SDK_DIR="$(cd "$SDK_SWIFT_DIR/../privchat-sdk" && pwd)"
TARGET_DIR="${SDK_DIR}/target"
GENERATED_DIR="${SDK_SWIFT_DIR}/generated"
FFI_CRATE="privchat-ffi"
LIB_NAME="libprivchat_ffi"

mkdir -p "${GENERATED_DIR}"/{ios,simulator}
export IOS_SDK_PATH=$(xcrun --show-sdk-path --sdk iphoneos)

echo "Building for iOS (device)..."
(cd "${SDK_DIR}" && cargo build -p ${FFI_CRATE} --release --target aarch64-apple-ios)

echo "Building for iOS Simulator (Apple Silicon)..."
(cd "${SDK_DIR}" && cargo build -p ${FFI_CRATE} --release --target aarch64-apple-ios-sim)

echo "Building for iOS Simulator (Intel)..."
(cd "${SDK_DIR}" && cargo build -p ${FFI_CRATE} --release --target x86_64-apple-ios)

echo "Building for macOS (Apple Silicon)..."
(cd "${SDK_DIR}" && cargo build -p ${FFI_CRATE} --release --target aarch64-apple-darwin)

echo "Creating fat library for simulator..."
lipo -create \
  "${TARGET_DIR}/aarch64-apple-ios-sim/release/${LIB_NAME}.a" \
  "${TARGET_DIR}/x86_64-apple-ios/release/${LIB_NAME}.a" \
  -output "${GENERATED_DIR}/simulator/${LIB_NAME}.a"

# Generate Swift bindings
echo "Generating Swift bindings..."
(cd "${SDK_DIR}/crates/privchat-ffi" && cargo run --manifest-path uniffi-bindgen/Cargo.toml --bin uniffi-bindgen -- \
  generate --library "${TARGET_DIR}/aarch64-apple-ios/release/${LIB_NAME}.a" \
  --language swift --out-dir "${GENERATED_DIR}/swift" \
  --config uniffi.toml)

# Headers for XCFramework
HEADERS_DIR="${GENERATED_DIR}/headers"
mkdir -p "${HEADERS_DIR}"
rm -rf "${HEADERS_DIR}"/*
mv "${GENERATED_DIR}"/swift/*.h "${HEADERS_DIR}" 2>/dev/null || true
# 只取第一个 .modulemap，避免重复 append 导致 redefinition
for f in "${GENERATED_DIR}"/swift/*.modulemap; do
  [ -f "$f" ] && cp "$f" "${HEADERS_DIR}/module.modulemap" && rm "$f" && break
done

# Create XCFramework (iOS device + simulator + macOS)
echo "Creating XCFramework..."
rm -rf "${GENERATED_DIR}/PrivchatFFI.xcframework"
xcodebuild -create-xcframework \
  -library "${TARGET_DIR}/aarch64-apple-ios/release/${LIB_NAME}.a" \
  -headers "${HEADERS_DIR}" \
  -library "${GENERATED_DIR}/simulator/${LIB_NAME}.a" \
  -headers "${HEADERS_DIR}" \
  -library "${TARGET_DIR}/aarch64-apple-darwin/release/${LIB_NAME}.a" \
  -headers "${HEADERS_DIR}" \
  -output "${GENERATED_DIR}/PrivchatFFI.xcframework"

# Copy generated Swift to Sources (preserve PrivchatClient.swift if exists)
mkdir -p "${SDK_SWIFT_DIR}/Sources/PrivchatSDK"
for f in "${GENERATED_DIR}"/swift/*.swift; do
  [ -f "$f" ] && cp "$f" "${SDK_SWIFT_DIR}/Sources/PrivchatSDK/"
done

# Cleanup
rm -rf "${GENERATED_DIR}/ios" "${GENERATED_DIR}/simulator" "${HEADERS_DIR}"

echo "✅ XCFramework built: ${GENERATED_DIR}/PrivchatFFI.xcframework"
