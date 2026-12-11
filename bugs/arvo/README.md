# ARVO Bug Reproducers

All entries are sourced from ARVO (`arvo.db`): pure-C projects, non-UBSan,
QASan-detectable, non-PIE executables that link libc dynamically and carry the
vulnerable project library statically. Every row passed
`docs/scripts/04_verify_elf_and_qasan.py` (ELF gate, BinRadar QASan, Taosc QASan)
against the current `loftix` `HEAD` build using standalone `@@` arguments, and
the reported fault frame matches the ARVO crash report / fix commit.

Reproduce with `guix expose -L /home/shhan/code/loftix <CVE>` (or via
`guix repl -L /home/shhan/code/loftix` before channel merge); add `-a` for the
statically linked package variant. QASan fault addresses come from the BinRadar
`afl-qemu-trace --asan host` run recorded under `docs/work/verify/`.

## c-blosc2

| CVE | ARVO localId | Match Tier | Mode | Guix Spec | Command | Evidence |
|---|---|---|---|---|---|---|
| CVE-2020-29367 | 42488251 | `1hop-ossfuzz` | `c-harness` | `c-blosc2-arvo-fuzz-static@0-0.d9a951facac6` | `~a` | `Heap-buffer-overflow WRITE 1`; fault `_sw32` @ `0x403a22`; Taosc QASan ok; tracer fault-ref & access_pc match |
| CVE-2023-37186 | 42515518 | `1hop-commit` | `c-harness` | `c-blosc2-arvo-fuzz-static@2.9.2` | `~a` | `Heap-use-after-free READ 4`; fault `ndlz4_decompress` @ `0x424d6d`; Taosc QASan ok; tracer fault-ref match (guest-signal) |
| CVE-2024-3203 | 42517712 | `2hop-commit-cve-tag` | `c-harness` | `c-blosc2-arvo-fuzz-static@2.9.2` | `~a` | `Heap-buffer-overflow READ 1`; fault `ndlz8_decompress` @ `0x4261bb`; Taosc QASan ok; tracer fault-ref match (guest-signal) |

## curl

| CVE | ARVO localId | Match Tier | Mode | Guix Spec | Command | Evidence |
|---|---|---|---|---|---|---|
| CVE-2018-1000122 | 42530888 | `2hop-commit-cve-tag` | `c-harness` | `curl-arvo-fuzz-static@7.58.0` | `~a` | `Heap-buffer-overflow READ {*}`; fault `rtsp_rtp_readwrite` @ `0x43af72`; Taosc QASan ok; tracer fault-ref & access_pc match; fix-contrast OK (curl 7.59.0-dev) |
| CVE-2018-1000301 | 42537800 | `2hop-commit-cve-tag` | `c-harness` | `curl-arvo-fuzz-static@7.59.0-0.7750b14be12a` | `~a` | `Heap-buffer-overflow READ 1`; fault `rtsp_rtp_readwrite` @ `0x43e1e8`; Taosc QASan ok; tracer differs (fault-ref=None, access_pc=None) |

## ffmpeg

| CVE | ARVO localId | Match Tier | Mode | Guix Spec | Command | Evidence |
|---|---|---|---|---|---|---|
| CVE-2017-9994 | 42474806 | `1hop-ossfuzz` | `c-harness` | `ffmpeg-arvo-fuzz-static@3.4-dev-0.3624d45ddbe9` | `~a` | `Heap-buffer-overflow WRITE 4`; fault `intra_predict` @ `0x41a05e`; Taosc QASan ok; tracer differs (fault-ref=0x42b140, access_pc=None) |
| CVE-2017-9995 | 42475294 | `1hop-ossfuzz` | `c-harness` | `ffmpeg-arvo-fuzz-static@3.4-dev-0.3624d45ddbe9` | `~a` | `Heap-buffer-overflow WRITE 4`; fault `decompress_i` @ `0x40ad91`; Taosc QASan ok; tracer access_pc match (fault-ref 0x413e15) |
| CVE-2017-9996 | 42474183 | `1hop-ossfuzz` | `c-harness` | `ffmpeg-arvo-fuzz-static@3.4-dev-0.3624d45ddbe9` | `~a` | `Heap-buffer-overflow WRITE {*}`; fault `bytestream2_get_buffer` @ `0x40483f`; Taosc QASan ok; tracer fault-ref & access_pc match |
| CVE-2019-11338 | 42474256 | `1hop-commit` | `c-harness` | `ffmpeg-arvo-fuzz-static@4.2-dev-0.6dc1da416e14` | `~a` | `UNKNOWN WRITE`; fault `luma_intra_pred_mode` @ `0x40dcb3`; Taosc QASan ok; tracer fault-ref match (guest-signal) |
| CVE-2019-11339 | 42473419 | `1hop-commit` | `c-harness` | `ffmpeg-arvo-fuzz-static@4.1-dev-0.844ff494696e` | `~a` | `Heap-buffer-overflow WRITE 2`; fault `mpv_reconstruct_mb_internal` @ `0x41c845`; Taosc QASan ok; tracer differs (fault-ref=None, access_pc=None) |
| CVE-2019-17542 | 42476560 | `1hop-ossfuzz` | `c-harness` | `ffmpeg-arvo-fuzz-static@4.2-dev-0.dd357d76e5fa` | `~a` | `Heap-buffer-overflow WRITE 1`; fault `vqa_decode_chunk` @ `0x4104c4`; Taosc QASan ok; tracer differs (fault-ref=0x410486, access_pc=None) |
| CVE-2020-12284 | 42480798 | `1hop-ossfuzz` | `c-harness` | `ffmpeg-arvo-fuzz-static@4.3-dev-0.9f7b2b37e3c6` | `~a` | `Heap-buffer-overflow WRITE {*}`; fault `cbs_jpeg_split_fragment` @ `0x40c589`; Taosc QASan ok; tracer access_pc match (fault-ref 0x41b987) |
| CVE-2020-35964 | 42488451 | `1hop-ossfuzz` | `c-harness` | `ffmpeg-arvo-fuzz-static@4.4-dev-0.6bdfea8d4b36` | `~a` | `Heap-buffer-overflow WRITE {*}`; fault `avio_read` @ `0x4052ab`; Taosc QASan ok; tracer access_pc match (fault-ref 0x4117c6) |
| CVE-2020-35965 | 42488351 | `1hop-ossfuzz` | `cli` | `ffmpeg-static@4.4-dev-0.a406dde1d21b` | `-nostdin -f exr_pipe -i ~a -f null -` | `Heap-buffer-overflow WRITE {*}`; fault `decode_frame` @ `0x462d0e`; Taosc QASan ok; tracer fault-ref & access_pc match |
| CVE-2023-46407 | 42528991 | `1hop-commit` | `c-harness` | `ffmpeg-arvo-fuzz-static@6.1-dev-0.e8a63b4763bf` | `~a` | `UNKNOWN WRITE`; fault `read_vlc_prefix` @ `0x42ed57`; Taosc QASan ok; tracer fault-ref match (guest-signal) |
| CVE-2024-22860 | 42527734 | `1hop-ossfuzz` | `c-harness` | `ffmpeg-arvo-fuzz-static@6.1-dev-0.e8a63b4763bf` | `~a` | `Heap-buffer-overflow WRITE {*}`; fault `jpegxl_anim_read_packet` @ `0x414d1b`; Taosc QASan ok; tracer access_pc match (fault-ref 0x43e22f) |
| CVE-2024-22862 | 42527871 | `1hop-ossfuzz` | `cli` | `ffmpeg-static@6.1-dev-0.e8a63b4763bf` | `-nostdin -i ~a -f null -` | `UNKNOWN READ`; fault `skip_boxes` @ `0x4735fe`; Taosc QASan ok; tracer fault-ref match (guest-signal) |
| CVE-2024-31581 | 42528415 | `1hop-commit` | `cli` | `ffmpeg-static@6.1-dev-0.f00222e81f7d` | `-nostdin -i ~a -f null -` | `Heap-buffer-overflow READ 2`; fault `cbs_h266_read_pps` @ `0x484184`; Taosc QASan ok; tracer fault-ref match (guest-signal) |

## freetype2

| CVE | ARVO localId | Match Tier | Mode | Guix Spec | Command | Evidence |
|---|---|---|---|---|---|---|
| CVE-2016-10328 | 42490980 | `1hop-ossfuzz` | `c-harness` | `freetype2-arvo-fuzz-static@2.7-0.3bd79cc25749` | `~a` | `Heap-buffer-overflow WRITE 8`; fault `cff_parser_run` @ `0x42725a`; Taosc QASan ok; tracer differs (fault-ref=None, access_pc=None); fix-contrast OK (freetype2 2.7.1-fa437d) |
| CVE-2017-7857 | 42539076 | `1hop-ossfuzz` | `c-harness` | `freetype2-arvo-fuzz-static@2.7.1-0.27fee7f8c6ae` | `~a` | `Heap-buffer-overflow WRITE 4`; fault `TT_Get_MM_Var` @ `0x415fa8`; Taosc QASan ok; tracer fault-ref match (guest-signal); fix-contrast OK (freetype2 2.7.1-fa437d) |
| CVE-2017-7858 | 42538854 | `1hop-commit` | `c-harness` | `freetype2-arvo-fuzz-static@2.7.1-0.27fee7f8c6ae` | `~a` | `Heap-buffer-overflow WRITE 8`; fault `TT_Get_MM_Var` @ `0x415fa8`; Taosc QASan ok; tracer fault-ref match (guest-signal); fix-contrast OK (freetype2 2.7.1-fa437d) |
| CVE-2017-7864 | 42515416 | `1hop-ossfuzz` | `c-harness` | `freetype2-arvo-fuzz-static@2.7.1-0.fa437d8d3c38` | `~a` | `Heap-buffer-overflow WRITE 1`; fault `tt_size_reset` @ `0x40ffde`; Taosc QASan ok; tracer differs (fault-ref=0x40321a, access_pc=None) |

## gpac

| CVE | ARVO localId | Match Tier | Mode | Guix Spec | Command | Evidence |
|---|---|---|---|---|---|---|
| CVE-2021-31255 | 42494318 | `1hop-commit` | `cli` | `gpac-static@1.0.1-0.d443c0a7b34b` | `-info ~a` | `Heap-buffer-overflow READ 9`; fault `abst_box_read` @ `0x555e98`; Taosc QASan ok; tracer fault-ref & access_pc match; fix-contrast OK (gpac 2.2.0) |
| CVE-2021-40569 | 42494317 | `1hop-commit` | `cli` | `gpac-static@1.0.1-0.d443c0a7b34b` | `-info ~a` | `Segv on unknown address`; fault `gf_list_count` @ `0x436525`; Taosc QASan ok; tracer differs (fault-ref=None, access_pc=None); fix-contrast OK (gpac 2.2.0) |
| CVE-2023-0358 | 42518828 | `1hop-commit` | `cli` | `gpac-static@2.2.0` | `-info ~a` | `Heap-use-after-free READ 1`; fault `gf_odf_vvc_cfg_read_bs` @ `0x572edc`; Taosc QASan ok; tracer fault-ref & access_pc match |

## imagemagick

| CVE | ARVO localId | Match Tier | Mode | Guix Spec | Command | Evidence |
|---|---|---|---|---|---|---|
| CVE-2019-15140 | 42474040 | `1hop-commit` | `c-harness` | `imagemagick-arvo-fuzz-static@7.0.8-42` | `~a` | `Heap-use-after-free WRITE 4`; fault `ReadImage` @ `0x427b3f`; Taosc QASan ok; tracer access_pc match (fault-ref 0x40db4f); fix-contrast OK (imagemagick 7.0.10-19) |
| CVE-2019-17541 | 42476458 | `1hop-ossfuzz` | `c-harness` | `imagemagick-arvo-fuzz-static@7.0.8-54` | `~a` | `Heap-use-after-free READ 8`; fault `DestroyStringInfo` @ `0x4862af`; Taosc QASan ok; tracer access_pc match (fault-ref 0x40f486); fix-contrast OK (imagemagick 7.0.10-19) |
| CVE-2019-17547 | 42477247 | `1hop-ossfuzz` | `c-harness` | `imagemagick-arvo-fuzz-static@7.0.8-61-0.492b1e98b1d9` | `~a` | `Heap-use-after-free READ 8`; fault `TraceBezier` @ `0x5da8c1`; Taosc QASan ok; tracer fault-ref match (guest-signal) |
| CVE-2020-13902 | 42482117 | `1hop-ossfuzz` | `cli` | `imagemagick-static@7.0.10-19` | `-limit memory 1000000000 -limit map 500000000 -limit width 2048 -limit height 2048 -limit list-length 16 ~a TIFF:/dev/null` | `Heap-buffer-overflow READ 16`; fault `BlobToStringInfo` @ `0x46dc15`; Taosc QASan ok; tracer fault-ref & access_pc match |

## leptonica

| CVE | ARVO localId | Match Tier | Mode | Guix Spec | Command | Evidence |
|---|---|---|---|---|---|---|
| CVE-2020-36278 | 42484909 | `1hop-ossfuzz` | `c-harness` | `leptonica-arvo-fuzz-static@1.79.0-0.56315e1081ef` | `~a` | `Heap-buffer-overflow READ 4`; fault `findNextBorderPixel` @ `0x406371`; Taosc QASan ok; tracer fault-ref & access_pc match |
| CVE-2020-36281 | 42483473 | `1hop-ossfuzz` | `c-harness` | `leptonica-arvo-fuzz-static@1.79.0-0.695ff35cab05` | `~a` | `Heap-buffer-overflow READ 1`; fault `pixFewColorsOctcubeQuantMixed` @ `0x417c9d`; Taosc QASan ok; tracer differs (fault-ref=0x40d58f, access_pc=0x40d586) |

## libarchive

| CVE | ARVO localId | Match Tier | Mode | Guix Spec | Command | Evidence |
|---|---|---|---|---|---|---|
| CVE-2020-9308 | 42481604 | `1hop-ossfuzz` | `cli` | `libarchive-static@3.4.1` | `-xOf ~a` | `Heap-buffer-overflow READ 1`; fault `read_bits_16` @ `0x433444`; Taosc QASan ok; tracer fault-ref & access_pc match; fix-contrast OK (libarchive 3.7.5) |
| CVE-2024-57970 | 373610438 | `2hop-issue-func-verified` | `c-harness` | `libarchive-arvo-fuzz-static@3.7.5-0.40ff837717b8` | `~a` | `Heap-buffer-overflow READ {*}`; fault `archive_mstring_copy_mbs_len` @ `0x439909`; Taosc QASan ok; tracer differs (fault-ref=None, access_pc=None); fix-contrast OK (libarchive 3.7.5) |
| CVE-2025-5915 | 42536665 | `2hop-issue-func-verified` | `c-harness` | `libarchive-arvo-fuzz-static@3.7.5` | `~a` | `Heap-buffer-overflow READ {*}`; fault `run_filters` @ `0x424571`; Taosc QASan ok; tracer fault-ref & access_pc match |

## libredwg

| CVE | ARVO localId | Match Tier | Mode | Guix Spec | Command | Evidence |
|---|---|---|---|---|---|---|
| CVE-2023-36272 | 42522842 | `1hop-commit` | `cli` | `libredwg-static@0.12.5-0.5363f2eaaa83` | `-y -o /dev/null ~a` | `Heap-buffer-overflow READ 1`; fault `bit_utf8_to_TU` @ `0x410660`; Taosc QASan ok; tracer fault-ref & access_pc match |

## mupdf

| CVE | ARVO localId | Match Tier | Mode | Guix Spec | Command | Evidence |
|---|---|---|---|---|---|---|
| CVE-2018-1000039 | 42519882 | `1hop-ossfuzz` | `cli` | `mupdf-static@1.12.0-0.80b591850303` | `draw -F png -o /dev/null ~a` | `Heap-use-after-free READ 4`; fault `add_range` @ `0x51d0b9`; Taosc QASan ok; tracer fault-ref & access_pc match |

## opensc

| CVE | ARVO localId | Match Tier | Mode | Guix Spec | Command | Evidence |
|---|---|---|---|---|---|---|
| CVE-2019-15945 | 42477333 | `1hop-commit` | `c-harness` | `opensc-arvo-fuzz-static@0.19.0-0.b0241eefa1b4` | `~a` | `Heap-buffer-overflow READ 1`; fault `decode_bit_string` @ `0x402766`; Taosc QASan ok; tracer fault-ref & access_pc match |
| CVE-2019-15946 | 42477340 | `1hop-commit` | `c-harness` | `opensc-arvo-fuzz-static@0.19.0-0.b0241eefa1b4` | `~a` | `Heap-buffer-overflow READ 1`; fault `asn1_decode_entry` @ `0x40a3da`; Taosc QASan ok; tracer fault-ref & access_pc match |
| CVE-2019-20792 | 42480215 | `1hop-ossfuzz` | `c-harness` | `opensc-arvo-fuzz-static@0.19.0-0.8fea658fe9b5` | `~a` | `Heap-double-free`; fault `coolkey_free_private_data` @ `0x45cd89`; Taosc QASan ok; tracer fault-ref match (guest-signal); fix-contrast OK (opensc 0.21.0) |
| CVE-2020-26570 | 42485889 | `1hop-ossfuzz` | `c-harness` | `opensc-arvo-fuzz-static@0.20.0-0.ee1c8073c2ec` | `~a` | `Heap-buffer-overflow WRITE 1`; fault `sc_oberthur_read_file` @ `0x4be7c5`; Taosc QASan ok; tracer fault-ref & access_pc match; fix-contrast OK (opensc 0.21.0) |
| CVE-2021-34193 | 42492330 | `1hop-ossfuzz` | `c-harness` | `opensc-arvo-fuzz-static@0.21.0` | `~a` | `Heap-buffer-overflow READ {*}`; fault `sc_pkcs15emu_oberthur_add_data` @ `0x4c4a49`; Taosc QASan ok; tracer fault-ref & access_pc match |
| CVE-2021-42778 | 42490187 | `1hop-ossfuzz` | `c-harness` | `opensc-arvo-fuzz-static@0.21.0` | `~a` | `Heap-double-free`; fault `sc_pkcs15_free_tokeninfo` @ `0x40ed72`; Taosc QASan ok; tracer fault-ref match (guest-signal) |
| CVE-2021-42779 | 42490918 | `1hop-ossfuzz` | `c-harness` | `opensc-arvo-fuzz-static@0.21.0` | `~a` | `Heap-use-after-free READ 4`; fault `sc_file_free` @ `0x4d5016`; Taosc QASan ok; tracer access_pc match (fault-ref 0x4c330a) |
| CVE-2024-1454 | 42530963 | `1hop-ossfuzz` | `c-harness` | `opensc-arvo-fuzz-static@0.24.0` | `~a` | `Heap-use-after-free READ 8`; fault `authentic_emu_update_tokeninfo` @ `0x4f5b40`; Taosc QASan ok; tracer access_pc match (fault-ref 0x4f5b65) |

## wasm3

| CVE | ARVO localId | Match Tier | Mode | Guix Spec | Command | Evidence |
|---|---|---|---|---|---|---|
| CVE-2021-38592 | 42496153 | `1hop-ossfuzz` | `cli` | `wasm3-static@0.5.0` | `--stack-size 128 --func fib ~a 10` | `Heap-buffer-overflow WRITE 8`; fault `op_Const64` @ `0x40cf07`; Taosc QASan ok; tracer access_pc match (fault-ref 0x4029c3) |
