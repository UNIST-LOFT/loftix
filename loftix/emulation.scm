;;; Emulator packages
;;;
;;; SPDX-FileCopyrightText: 2016 Ludovic Courtès
;;; SPDX-FileCopyrightText: 2019 Rutger Helling
;;; SPDX-FileCopyrightText: 2025-2026 Nguyễn Gia Phong
;;; SPDX-License-Identifier: GPL-3.0-or-later

(define-module (loftix emulation)
  #:use-module (gnu packages)
  #:use-module (gnu packages commencement)
  #:use-module (gnu packages debug)
  #:use-module (gnu packages virtualization)
  #:use-module (guix download)
  #:use-module (guix gexp)
  #:use-module (guix git-download)
  #:use-module (guix packages)
  #:use-module (guix utils))

(define-public qemu-for-aflplusplus-for-taosc
  ;; This cherry-picks the tracing fix while side-stepping:
  ;; https://github.com/AFLplusplus/qemuafl/pull/90
  (let ((revision "4")
        (commit "15ca888f23c652b977149080bd8d83668f3d04e4"))
    (hidden-package
     (package
       (inherit qemu-for-aflplusplus)
       (name "qemu")
       (version (git-version "5.2.50" revision commit))
       (source
        (origin
          (method git-fetch)
          (uri (git-reference
                (url "https://github.com/AFLplusplus/qemuafl")
                (commit commit)
                (recursive? #t)))
          (file-name (git-file-name name version))
          (sha256
           (base32
            "1786fy5jif78qz2wamddl4yfigmc0r1a719s5d2q1nxwkbwfqk1v"))))))))

(define-public qemu-for-fuzzolic
  (let ((base qemu-minimal)
        (base-version "4.1.1")
        (commit "5dd13fc54ade8ebeedfddf10a98dd2d672467bfd")
        (revision "0"))
    (hidden-package
     (package
       (inherit base)
       (synopsis "QEMU with symbolic tracer")
       (name "qemu-for-fuzzolic")
       (version (git-version base-version revision commit))
       (home-page "https://github.com/season-lab/qemu")
       (source
        (origin
          (method url-fetch)
          (uri (string-append "https://download.qemu.org/qemu-"
                              base-version ".tar.xz"))
          (sha256
           (base32 "1lm1jndfpc5sydwrxyiz5sms414zkcg9jdl0zx318qbjsayxnvzd"))
          (patches
           (cons
             (origin
               (method url-fetch)
               (uri (string-append home-page "/compare/v" base-version
                                   ".." commit ".diff"))
               (sha256
                (base32 "0z36g2qq0ssqhhcqdzd03wqf21rbpvwwkzz545il32yh8wgdznib"))
               (file-name (string-append name ".patch")))
             (search-patches
              "patches/qemu-for-fuzzolic-test-opts-range-beyond.patch")))))
       (arguments
        (substitute-keyword-arguments arguments
          ((#:configure-flags _ #~'())
           #~'("--target-list=x86_64-linux-user"))
          ((#:phases phases)
           #~(modify-phases #$phases
               (delete 'replace-firmwares)
               (delete 'patch-embedded-shebangs)
               (delete 'fix-optionrom-makefile)
               (delete 'disable-unusable-tests)
               ;; The `configure' script doesn't understand some of the
               ;; GNU options.  Thus, add a new phase that's compatible.
               (replace 'configure
                 (lambda* (#:key inputs configure-flags #:allow-other-keys)
                   (setenv "LDFLAGS" "-lrt")
                   (apply invoke
                     "./configure"
                     (string-append "--cc=" #$(cc-for-target))
                     ;; Some architectures insist on using HOST_CC.
                     (string-append "--host-cc=" #$(cc-for-target))
                     "--disable-debug-info" ; save build space
                     (string-append "--prefix=" #$output)
                     (string-append "--sysconfdir=/etc")
                     configure-flags)))
               (add-after 'install 'install-symbolic-header
                 (lambda* (#:key outputs #:allow-other-keys)
                   (install-file
                    "tcg/symbolic/symbolic-struct.h"
                    (string-append (assoc-ref outputs "out")
                                   "/include/qemu/tcg/symbolic"))))
               (delete 'install-plugins)
               (delete 'delete-firmwares)))))))))

(define-public qemu-for-binradar
  (let ((base-version "4.1.1")
        (commit "fc2c01e35e089b7ad844d6705de7298321aa0f3c")
        (revision "type-infer"))
    (hidden-package
      (package
        (inherit qemu-for-fuzzolic)
        (name "qemu-for-binradar")
        (version (git-version base-version revision commit))
        (home-page "https://github.com/UNIST-LOFT/qemu")
        (source
         (origin
           (method url-fetch)
           (uri (string-append "https://download.qemu.org/qemu-"
                               base-version ".tar.xz"))
           (sha256
            (base32 "1lm1jndfpc5sydwrxyiz5sms414zkcg9jdl0zx318qbjsayxnvzd"))
           (patches
            (list
             (origin
               (method url-fetch)
               (uri (string-append home-page "/compare/v" base-version
                                   ".." commit ".diff"))
               (sha256
                (base32
                 "1p4jxw9nxdvf5hj4fff44avgzswvsxs50n0gxcf1z72z541famy8"))
               (file-name (string-append name ".patch")))))))))))

(define-public qemu-for-aflplusplus-for-binradar
  (let ((base-version "5.2.50")
        (commit "8bbf628a4074a12cde473b65ef0bf10d4094ba08")
        (revision "targeted"))
    (hidden-package
      (package
        (inherit qemu-for-aflplusplus)
        (name "qemu-for-aflplusplus-for-binradar")
        (version (git-version base-version revision commit))
        (source
         (origin
           (method git-fetch)
           (uri (git-reference
                 (url "https://github.com/UNIST-LOFT/qemu")
                 (commit commit)
                 (recursive? #t)))
           (file-name (git-file-name name version))
           (sha256
            (base32 "1ly5blcwlkbg9qmi8mz83ygd0zq5ds4hzpfna4hz3k9l75v4war6"))
           (patches
            (search-patches "patches/qemu-io-uring-2.2.patch"
                            "patches/qemu-meson-0.57.patch"))))))))

(define-public qemu-for-binradar-stacktrace
  (let ((base-version "5.2.50")
        (commit "98fefe74e849d4c4863d023fc5ced8563765d833")
        (revision "binradar_stacktrace"))
    (hidden-package
      (package
        (inherit qemu-for-aflplusplus)
        (name "qemu-for-binradar-stacktrace")
        (version (git-version base-version revision commit))
        (source
         (origin
           (method git-fetch)
           (uri (git-reference
                 (url "https://github.com/UNIST-LOFT/qemu")
                 (commit commit)
                 (recursive? #t)))
           (file-name (git-file-name name version))
           (sha256
            (base32 "1xd6ich8c5c1y69b7k57vwwip9y56m6sqgwfhgkpb9177ckw8gyr"))
           (patches
            (search-patches "patches/qemu-io-uring-2.2.patch"))
           (modules '((guix build utils)))
           (snippet #~(substitute* "meson.build"
                        (("^  'hexagon'.*") "")))))))))
