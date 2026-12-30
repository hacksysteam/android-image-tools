<p align="center">
    <img width="160" src="assets/logo.svg" align="center" alt="Android Image Tools logo" />
    <h2 align="center">Android Image Tools</h2>
    <p align="center">Compiled Android image build tools for various architectures!</p>
</p>
<p align="center">
    <img alt="Download count" src="https://img.shields.io/github/downloads/hacksysteam/android-image-tools/total.svg" />
    <img alt="Android version" src="https://img.shields.io/badge/Android-16-blue.svg" />
    <br />
    <br />
</p>

Tools for building Android images, compiled from their official sources. The Android tools are built with the
small changes in [patches](patches).

## Supported Android Versions

* **16** (`android-16.0.0_r1`)

## Supported Architectures

* ARM64
* x86_64

## Tools

| Name       | What it does                                             |
|------------|----------------------------------------------------------|
| dex2oat    | Compiles Android apps and framework files to native code |
| profman    | Creates and reads the profiles that guide dex2oat        |
| oatdump    | Shows the contents of files created by dex2oat           |
| dexdump    | Shows the classes and code inside a dex file             |
| aapt2      | Packs app resources and shows what an APK contains       |
| lpmake     | Creates a super image from partition images              |
| lpdump     | Shows the partition layout of a super image              |
| lpunpack   | Extracts the partition images from a super image         |
| avbtool    | Signs and verifies images for Android Verified Boot      |
| fec        | Adds and checks error correction data in images          |
| smali      | Assembles smali text files into a dex file               |
| baksmali   | Takes a dex file apart into smali text files             |
| zipalign   | Aligns the files inside APK and other ZIP archives       |
| mkfs.ext4  | Creates ext4 file systems                                |
| e2fsck     | Checks and repairs ext4 file systems                     |
| debugfs    | Reads and changes files inside ext4 images               |
| tune2fs    | Changes the settings of ext4 file systems                |
| mkfs.f2fs  | Creates F2FS file systems                                |
| sload.f2fs | Copies files into F2FS images                            |
| mkfs.erofs | Creates EROFS images, the usual format of system images  |
| fsck.erofs | Checks and extracts EROFS images                         |
| dtc        | Compiles device trees                                    |
| fdtget     | Reads values from a compiled device tree                 |
| fdtput     | Changes values in a compiled device tree                 |
| lz4        | Compresses and decompresses lz4 files                    |
| xz         | Compresses and decompresses xz files                     |

Most tools are single static files, so they run on any Linux distribution. Three need something installed:

* avbtool needs Python 3 and OpenSSL
* smali and baksmali need Java

## Downloads

Compiled tools are available in the [Releases](https://github.com/hacksysteam/android-image-tools/releases) section.

### Android 16

| Architecture | Download |
|--------------|----------|
| ARM64        | [android-image-tools-linux-arm64.zip](https://github.com/hacksysteam/android-image-tools/releases/download/android-16.0.0_r1/android-image-tools-linux-arm64.zip) |
| x86_64       | [android-image-tools-linux-x86_64.zip](https://github.com/hacksysteam/android-image-tools/releases/download/android-16.0.0_r1/android-image-tools-linux-x86_64.zip) |

## Local Compilation Instructions

You need an x86_64 Linux machine with Docker and Java. The sources are downloaded automatically.

```sh
$ git clone https://github.com/hacksysteam/android-image-tools
$ cd android-image-tools
$ make build ARCH=arm64
```

Use `ARCH=x86_64` for x86_64. The tools are written to `out/tools`.

The ARM64 build on an x86_64 machine also needs QEMU for Docker:

```sh
$ docker run --privileged --rm tonistiigi/binfmt --install arm64
```

## License

The build scripts are licensed under [GPL-3.0](LICENSE). Each tool keeps the license of its own project; the
license files are in the `licenses` folder of each download.
