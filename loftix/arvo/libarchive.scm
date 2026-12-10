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
            libarchive-3.7.5
            libarchive-static-3.7.5
            libarchive-with-asan-3.7.5
            libarchive-3.7.5-0.40ff837717b8
            libarchive-static-3.7.5-0.40ff837717b8
            libarchive-with-asan-3.7.5-0.40ff837717b8))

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
