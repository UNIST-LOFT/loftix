;;; ARVO vulnerable versions of libarchive
;;;
;;; SPDX-FileCopyrightText: 2026 UNIST Lab of Software
;;; SPDX-License-Identifier: GPL-3.0-or-later

(define-module (loftix arvo libarchive)
  #:use-module (gnu packages autotools)
  #:use-module (gnu packages backup)
  #:use-module (gnu packages pkg-config)
  #:use-module (guix gexp)
  #:use-module (guix packages)
  #:use-module (guix utils)
  #:use-module (loftix arvo)
  #:export (libarchive-3.4.1
            libarchive-static-3.4.1
            libarchive-with-asan-3.4.1
            libarchive-3.6.0
            libarchive-static-3.6.0
            libarchive-with-asan-3.6.0
            libarchive-arvo-fuzz-3.6.0
            libarchive-arvo-fuzz-static-3.6.0
            libarchive-arvo-fuzz-with-asan-3.6.0
            libarchive-3.7.5
            libarchive-static-3.7.5
            libarchive-with-asan-3.7.5
            libarchive-arvo-fuzz-3.7.5
            libarchive-arvo-fuzz-static-3.7.5
            libarchive-arvo-fuzz-with-asan-3.7.5
            libarchive-3.7.5-0.40ff837717b8
            libarchive-static-3.7.5-0.40ff837717b8
            libarchive-with-asan-3.7.5-0.40ff837717b8
            libarchive-arvo-fuzz-3.7.5-0.40ff837717b8
            libarchive-arvo-fuzz-static-3.7.5-0.40ff837717b8
            libarchive-arvo-fuzz-with-asan-3.7.5-0.40ff837717b8))

;; bsdtar TEST_CMD is "-xOf @@" for 3.4.1 and 3.6.0.  Both 3.7.5
;; groups use "--options zip:ignorecrc32,tar:read_concatenated_archives,tar:mac-ext
;; --passphrase secret -xOf @@".
(define (libarchive-at-ref ref version checksum)
  (package
    (inherit libarchive)
    (version version)
    (source
     (arvo-git-origin "libarchive" version
                      "https://github.com/libarchive/libarchive.git"
                      ref checksum))
    (native-inputs
     (modify-inputs (package-native-inputs libarchive)
       (prepend (if (version>=? version "3.7.5") autoconf-2.71 autoconf)
                automake libtool pkg-config)))
    (arguments
     (substitute-keyword-arguments (package-arguments libarchive)
       ((#:configure-flags _)
        #~'("--without-openssl" "--disable-shared" "--enable-static"))
       ((#:tests? _ #f) #f)))))

(define-public libarchive-3.4.1
  (libarchive-at-ref "v3.4.1" "3.4.1"
                    "1jb90l7fzwf25sh3xb5mx5mgya6v02825dz7vj6xz6m0ac177xwf"))

(define-public libarchive-static-3.4.1
  (arvo-non-pie-static libarchive-3.4.1))

(define-public libarchive-with-asan-3.4.1
  (arvo-with-asan libarchive-3.4.1))

(define-public libarchive-3.6.0
  (libarchive-at-ref "v3.6.0" "3.6.0"
                    "1lbm01jla9q189551agayi3zy32pk2bhsfhmqbk7z0xixgcra1ba"))

(define-public libarchive-static-3.6.0
  (arvo-non-pie-static libarchive-3.6.0))

(define-public libarchive-with-asan-3.6.0
  (arvo-with-asan libarchive-3.6.0))

(define-public libarchive-3.7.5
  (libarchive-at-ref "v3.7.5" "3.7.5"
                    "0yxjrrhvxy0csdfgxqrdinhf3i7ncnpwqjdnalzmya6h52il85vn"))

(define-public libarchive-static-3.7.5
  (arvo-non-pie-static libarchive-3.7.5))

(define-public libarchive-with-asan-3.7.5
  (arvo-with-asan libarchive-3.7.5))

(define-public libarchive-3.7.5-0.40ff837717b8
  (libarchive-at-ref "40ff837717b89e9a5d2c735758f503d124d17b72"
                    "3.7.5-0.40ff837717b8"
                    "1d04rn3zxvqi18mik6wfkw9s8pdfd662dwafhacx2f9pl4ivl8hr"))

(define-public libarchive-static-3.7.5-0.40ff837717b8
  (arvo-non-pie-static libarchive-3.7.5-0.40ff837717b8))

(define-public libarchive-with-asan-3.7.5-0.40ff837717b8
  (arvo-with-asan libarchive-3.7.5-0.40ff837717b8))

;; Pure-C ports of the OSS-Fuzz libarchive_fuzzer harnesses (the originals
;; only used std::vector for a page-sized scratch buffer and reinterpret_cast).
;; Needed for CVE-2022-26280 (3.6.0), CVE-2024-57970 (3.7.5-0.40ff837717b8),
;; and CVE-2025-5915 (3.7.5), where bsdtar does not match OSS-Fuzz's
;; in-memory callback / DONT_FAIL_ON_CRC_ERROR / format-enable configuration.
(define %libarchive-fuzzer-3.6-c
  "#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>
#include <unistd.h>
#include \"archive.h\"

struct Buffer {
  const uint8_t *buf;
  size_t len;
};

static ssize_t reader_callback(struct archive *a, void *client_data,
                               const void **block) {
  struct Buffer *buffer = (struct Buffer *)client_data;
  ssize_t len = (ssize_t)buffer->len;
  (void)a;
  *block = buffer->buf;
  buffer->len = 0;
  return len;
}

int LLVMFuzzerTestOneInput(const uint8_t *buf, size_t len) {
  struct archive *a = archive_read_new();
  size_t page_sz = (size_t)getpagesize();
  uint8_t *data_buffer = (uint8_t *)calloc(1, page_sz);
  struct Buffer buffer = {buf, len};
  struct archive_entry *entry = NULL;

  if (!a || !data_buffer) {
    free(data_buffer);
    if (a)
      archive_read_free(a);
    return 0;
  }

  archive_read_support_filter_all(a);
  archive_read_support_format_all(a);
  archive_read_open(a, &buffer, NULL, reader_callback, NULL);

  while (1) {
    int ret = archive_read_next_header(a, &entry);
    ssize_t r;
    if (ret == ARCHIVE_EOF || ret == ARCHIVE_FATAL)
      break;
    if (ret == ARCHIVE_RETRY)
      continue;
    while ((r = archive_read_data(a, data_buffer, page_sz)) > 0)
      ;
    if (r == ARCHIVE_FATAL)
      break;
  }

  free(data_buffer);
  archive_read_free(a);
  return 0;
}
")

(define %libarchive-fuzzer-3.7-c
  "#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>
#include <unistd.h>
#include \"archive.h\"
#include \"archive_entry.h\"

int LLVMFuzzerTestOneInput(const uint8_t *buf, size_t len) {
  struct archive *a = archive_read_new();
  size_t page_sz = (size_t)getpagesize();
  uint8_t *data_buffer = (uint8_t *)calloc(1, page_sz);

  if (!a || !data_buffer) {
    free(data_buffer);
    if (a)
      archive_read_free(a);
    return 0;
  }

  archive_read_support_filter_all(a);
  archive_read_support_format_all(a);
  archive_read_support_format_empty(a);
  archive_read_support_format_raw(a);
  archive_read_support_format_gnutar(a);

  if (ARCHIVE_OK != archive_read_set_options(
          a, \"zip:ignorecrc32,tar:read_concatenated_archives,tar:mac-ext\")) {
    free(data_buffer);
    archive_read_free(a);
    return 0;
  }

  archive_read_add_passphrase(a, \"secret\");

  if (ARCHIVE_OK != archive_read_open_memory(a, buf, len)) {
    free(data_buffer);
    archive_read_free(a);
    return 0;
  }

  while (1) {
    struct archive_entry *entry = NULL;
    int ret = archive_read_next_header(a, &entry);
    ssize_t r;
    if (ret == ARCHIVE_EOF || ret == ARCHIVE_FATAL)
      break;
    if (ret == ARCHIVE_RETRY)
      continue;

    (void)archive_entry_pathname(entry);
    (void)archive_entry_pathname_utf8(entry);
    (void)archive_entry_pathname_w(entry);
    (void)archive_entry_atime(entry);
    (void)archive_entry_birthtime(entry);
    (void)archive_entry_ctime(entry);
    (void)archive_entry_dev(entry);
    (void)archive_entry_digest(entry, ARCHIVE_ENTRY_DIGEST_SHA1);
    (void)archive_entry_filetype(entry);
    (void)archive_entry_gid(entry);
    (void)archive_entry_is_data_encrypted(entry);
    (void)archive_entry_is_encrypted(entry);
    (void)archive_entry_is_metadata_encrypted(entry);
    (void)archive_entry_mode(entry);
    (void)archive_entry_mtime(entry);
    (void)archive_entry_size(entry);
    (void)archive_entry_uid(entry);

    while ((r = archive_read_data(a, data_buffer, page_sz)) > 0)
      ;
    if (r == ARCHIVE_FATAL)
      break;
  }

  archive_read_has_encrypted_entries(a);
  archive_read_format_capabilities(a);
  archive_file_count(a);
  archive_seek_data(a, 0, SEEK_SET);

  free(data_buffer);
  archive_read_free(a);
  return 0;
}
")

(define* (libarchive-arvo-fuzz-package base #:key name harness-c
                                       (ignore-crc? #f))
  (package
    (inherit base)
    (name name)
    (arguments
     (substitute-keyword-arguments (package-arguments base)
       ((#:phases phases #~%standard-phases)
        (with-imported-modules '((loftix transform))
          #~(modify-phases #$phases
              #$@(if ignore-crc?
                     (list
                      #~(add-before 'configure 'enable-dont-fail-on-crc-error
                          (lambda _
                            (use-modules (loftix transform))
                            (append-env "CFLAGS"
                                        "-DDONT_FAIL_ON_CRC_ERROR=1" #f))))
                     '())
              (add-after 'install 'build-arvo-harness
                (lambda* (#:key outputs #:allow-other-keys)
                  (use-modules (ice-9 popen) (ice-9 rdelim)
                               (srfi srfi-1) (srfi srfi-13))
                  (let* ((out (assoc-ref outputs "out"))
                         (bin (string-append out "/bin"))
                         (cc #$(cc-for-target)))
                    (setenv "PKG_CONFIG_PATH"
                            (string-append out "/lib/pkgconfig:"
                                           (or (getenv "PKG_CONFIG_PATH") "")))
                    (let* ((port (open-pipe* OPEN_READ "pkg-config"
                                             "--libs" "--static" "libarchive"))
                           (raw (string-trim-both (read-delimited "" port)))
                           (libs (filter (lambda (tok)
                                           (not (string=? tok "-larchive")))
                                         (string-tokenize raw))))
                      (unless (zero? (close-pipe port))
                        (error "pkg-config failed for libarchive"))
                      (mkdir-p bin)
                      (call-with-output-file "arvo_standalone_main.c"
                        (lambda (p) (display #$%arvo-standalone-main-c p)))
                      (call-with-output-file "arvo_libarchive_fuzzer.c"
                        (lambda (p) (display #$harness-c p)))
                      (apply invoke cc
                             (append
                              (string-tokenize (or (getenv "CFLAGS")
                                                   #$%arvo-cflags))
                              (list (string-append "-I" out "/include")
                                    "arvo_libarchive_fuzzer.c"
                                    "arvo_standalone_main.c"
                                    (string-append out "/lib/libarchive.a"))
                              libs
                              (string-tokenize (or (getenv "LDFLAGS")
                                                   #$%arvo-ldflags))
                              (list "-o" (string-append bin
                                                        "/libarchive_fuzzer")))))))))))))))

(define-public libarchive-arvo-fuzz-3.6.0
  (libarchive-arvo-fuzz-package libarchive-static-3.6.0
                                #:name "libarchive-arvo-fuzz"
                                #:harness-c %libarchive-fuzzer-3.6-c))

(define-public libarchive-arvo-fuzz-static-3.6.0
  (libarchive-arvo-fuzz-package libarchive-static-3.6.0
                                #:name "libarchive-arvo-fuzz-static"
                                #:harness-c %libarchive-fuzzer-3.6-c))

(define-public libarchive-arvo-fuzz-with-asan-3.6.0
  (libarchive-arvo-fuzz-package libarchive-with-asan-3.6.0
                                #:name "libarchive-arvo-fuzz-with-asan"
                                #:harness-c %libarchive-fuzzer-3.6-c))

(define-public libarchive-arvo-fuzz-3.7.5
  (libarchive-arvo-fuzz-package libarchive-static-3.7.5
                                #:name "libarchive-arvo-fuzz"
                                #:harness-c %libarchive-fuzzer-3.7-c
                                #:ignore-crc? #t))

(define-public libarchive-arvo-fuzz-static-3.7.5
  (libarchive-arvo-fuzz-package libarchive-static-3.7.5
                                #:name "libarchive-arvo-fuzz-static"
                                #:harness-c %libarchive-fuzzer-3.7-c
                                #:ignore-crc? #t))

(define-public libarchive-arvo-fuzz-with-asan-3.7.5
  (libarchive-arvo-fuzz-package libarchive-with-asan-3.7.5
                                #:name "libarchive-arvo-fuzz-with-asan"
                                #:harness-c %libarchive-fuzzer-3.7-c
                                #:ignore-crc? #t))

(define-public libarchive-arvo-fuzz-3.7.5-0.40ff837717b8
  (libarchive-arvo-fuzz-package libarchive-static-3.7.5-0.40ff837717b8
                                #:name "libarchive-arvo-fuzz"
                                #:harness-c %libarchive-fuzzer-3.7-c
                                #:ignore-crc? #t))

(define-public libarchive-arvo-fuzz-static-3.7.5-0.40ff837717b8
  (libarchive-arvo-fuzz-package libarchive-static-3.7.5-0.40ff837717b8
                                #:name "libarchive-arvo-fuzz-static"
                                #:harness-c %libarchive-fuzzer-3.7-c
                                #:ignore-crc? #t))

(define-public libarchive-arvo-fuzz-with-asan-3.7.5-0.40ff837717b8
  (libarchive-arvo-fuzz-package libarchive-with-asan-3.7.5-0.40ff837717b8
                                #:name "libarchive-arvo-fuzz-with-asan"
                                #:harness-c %libarchive-fuzzer-3.7-c
                                #:ignore-crc? #t))
