;;; Packages with bugs
;;;
;;; SPDX-FileCopyrightText: 2012, 2014-2015 Ludovic Courtès
;;; SPDX-FileCopyrightText: 2013 Andreas Enge
;;; SPDX-FileCopyrightText: 2013 John Darrington
;;; SPDX-FileCopyrightText: 2014 Eric Bavier
;;; SPDX-FileCopyrightText: 2014-2015 David Thompson
;;; SPDX-FileCopyrightText: 2016 Efraim Flashner
;;; SPDX-FileCopyrightText: 2016, 2020 Tobias Geerinckx-Rice
;;; SPDX-FileCopyrightText: 2017-2019 Marius Bakke
;;; SPDX-FileCopyrightText: 2024-2026 Nguyễn Gia Phong
;;; SPDX-FileCopyrightText: 2025 Cayetano Santos
;;; SPDX-FileCopyrightText: 2025 bdunahu
;;; SPDX-License-Identifier: GPL-3.0-or-later

(define-module (loftix bugs)
  #:use-module (gnu packages)
  #:use-module (gnu packages audio)
  #:use-module (gnu packages autotools)
  #:use-module (gnu packages backup)
  #:use-module (gnu packages base)
  #:use-module (gnu packages bioinformatics)
  #:use-module (gnu packages bison)
  #:use-module (gnu packages compiler-tools)
  #:use-module (gnu packages compression)
  #:use-module (gnu packages ebook)
  #:use-module (gnu packages elf)
  #:use-module (gnu packages engineering)
  #:use-module (gnu packages fontutils)
  #:use-module (gnu packages image)
  #:use-module (gnu packages javascript)
  #:use-module (gnu packages libevent)
  #:use-module (gnu packages llvm)
  #:use-module (gnu packages maths)
  #:use-module (gnu packages mp3)
  #:use-module (gnu packages pdf)
  #:use-module (gnu packages perl)
  #:use-module (gnu packages pkg-config)
  #:use-module (gnu packages python)
  #:use-module (gnu packages ruby)
  #:use-module (gnu packages swig)
  #:use-module (gnu packages tls)
  #:use-module (gnu packages xml)
  #:use-module (gnu packages web)
  #:use-module (guix build-system)
  #:use-module (guix build-system copy)
  #:use-module (guix build-system gnu)
  #:use-module (guix download)
  #:use-module (guix gexp)
  #:use-module (guix git-download)
  #:use-module ((guix licenses) #:prefix license:)
  #:use-module (guix packages)
  #:use-module (guix utils)
  #:use-module ((srfi srfi-1) #:select (alist-delete)))

(define-public bux
  (package
    (name "bux")
    (version "2026.12.23")
    (source
     (origin
       (method git-fetch)
       (uri (git-reference
             (url "https://github.com/UNIST-LOFT/loftix")
             (commit "c51119801a1ed9789205bf4fec1fe2c633de9d89")))
       (file-name (git-file-name name version))
       (sha256
        (base32 "0rh91f2hd44mvgw9jc2ps9yb9h2ppwm8br9qqklp8wzdvqqfdc6x"))))
    (build-system copy-build-system)
    (arguments
     (list #:install-plan
           #~'(("bugs/cve" "share/bux/cve")
               ("bugs/maptools" "share/bux/maptools"))))
    (home-page "https://github.com/UNIST-LOFT/loftix")
    (synopsis "Common bug reproducers")
    (description synopsis)
    (license license:gpl3+)))

(define-public audiofile-unpatched
  (package
    (inherit audiofile)
    (name "audiofile-unpatched")
    (source
     (origin
       (inherit (package-source audiofile))
       (patches (filter (lambda (patch)
                          (let ((prefix "audiofile-fix-"))
                            (string= (basename patch)
                                     prefix 0 (string-length prefix))))
                        (origin-patches (package-source audiofile))))))
    (properties
     (alist-delete 'lint-hidden-cve (package-properties audiofile)))))

(define (with-ubsan base)
  (package
    (inherit base)
    (name (string-append (package-name base) "-with-ubsan"))
    (arguments
     (case (build-system-name (package-build-system base))
       ((gnu)
        (substitute-keyword-arguments arguments
          ((#:make-flags flags #~'())
           (with-imported-modules '((loftix transform))
             #~((@ (loftix transform) append-make-flag)
                #$flags
                '(("CFLAGS"
                   "-fsanitize=undefined -fno-sanitize-recover=undefined"
                   "-O2 -g")
                  ("LDFLAGS" "-fsanitize=undefined")))))
          ((#:tests? _ #f)
           #f)))))))

(define-public audiofile-unpatched-with-ubsan
  (with-ubsan audiofile-unpatched))

(define (static base)
  (package
    (inherit base)
    (name (string-append (package-name base) "-static"))
    (arguments
     (case (build-system-name (package-build-system base))
       ((cmake)
        (substitute-keyword-arguments arguments
          ((#:phases phases #~%standard-phases)
           (with-imported-modules '((loftix transform))
             #~(modify-phases #$phases
                 (add-before 'configure 'set-env
                   (lambda _
                     (use-modules (loftix transform))
                     (append-env "LDFLAGS" "-static" #f))))))
          ((#:tests? _ #f)
           #f)))
       ((gnu)
        (substitute-keyword-arguments arguments
          ((#:make-flags flags #~'())
           (with-imported-modules '((loftix transform))
             #~((@ (loftix transform) append-make-flag)
                #$flags
                '(("LDFLAGS" "-static")))))
          ((#:tests? _ #f)
           #f)))))))

(define-public audiofile-unpatched-static
  (package
    (inherit (static audiofile-unpatched))
    (arguments
     (substitute-keyword-arguments arguments
       ((#:phases phases #~%standard-phases)
        #~(modify-phases #$phases
            (add-before 'configure 'set-env
              (lambda _ (setenv "LIBS" "-lm")))))))))

(define (at-version base version uri checksum)
  (package
    (inherit base)
    (version version)
    (source
     (let ((src (package-source base)))
       (origin
         (inherit src)
         (uri uri)
         (sha256 (base32 checksum))
         (file-name (cond ((eq? (origin-method src) git-fetch)
                           (git-file-name (package-name base) version))
                          ((eq? (origin-method src) url-fetch)
                           (origin-file-name src)))))))))

(define (binutils-at-version base version checksum)
  (at-version
   (package
     (inherit base)
     (source
      (origin
        (inherit (package-source base))
        (patches '()))))
   version
   (string-append "mirror://gnu/binutils/binutils-" version ".tar.bz2")
   checksum))

(define-public binutils-2.32
  (binutils-at-version
   binutils-2.33
   "2.32"
   "0b8767nyal1bc4cyzg5h9iis8kpkln1i3wkamig75cifj1fb2f6y"))

(define-public binutils-2.30
  (binutils-at-version
   binutils-2.33
   "2.30"
   "028cklfqaab24glva1ks2aqa1zxa6w6xmc8q34zs1sb7h22dxspg"))

(define-public binutils-2.29
  (binutils-at-version
   binutils-2.33
   "2.29"
   "1gqfyksdnj3iir5gzyvlp785mnk60g1pll6zbzbslfchhr4rb8i9"))

(define-public binutils-2.27
  (binutils-at-version
   binutils-2.33
   "2.27"
   "125clslv17xh1sab74343fg6v31msavpmaa1c1394zsqa773g5rn"))

(define (with-asan base)
  (package
    (inherit base)
    (name (string-append (package-name base) "-with-asan"))
    (arguments
     (substitute-keyword-arguments arguments
       ((#:phases phases #~%standard-phases)
        (with-imported-modules '((loftix transform))
          #~(modify-phases #$phases
              (add-after 'unpack 'set-env
                (lambda _
                  (use-modules (loftix transform))
                  (append-env "CFLAGS" "-fsanitize=address" "-O2 -g")
                  (append-env "LDFLAGS" "-fsanitize=address" #f)
                  (setenv "ASAN_OPTIONS" "detect_leaks=0"))))))
       ((#:tests? _ #f)
        #f)))))

(define-public binutils-with-asan-2.32 (with-asan binutils-2.32))
(define-public binutils-with-asan-2.30 (with-asan binutils-2.30))
(define-public binutils-with-asan-2.29 (with-asan binutils-2.29))
(define-public binutils-with-asan-2.27 (with-asan binutils-2.27))

(define-public coreutils-8.27
  (package
    (inherit coreutils)
    (version "8.27")
    (source
     (origin
       (method url-fetch)
       (uri (string-append "mirror://gnu/coreutils/coreutils-" version
                           ".tar.xz"))
       (sha256 (base32 "0sv547572iq8ayy8klir4hnngnx92a9nsazmf1wgzfc7xr4x74c8"))
       (patches (search-patches
                 "patches/coreutils-gnulib-glibc-2.28.patch"))))
    (arguments
     (substitute-keyword-arguments arguments
       ((#:tests? _ #f)
        #f)))))

(define (coreutils-at-version base version checksum)
  (at-version
   base
   version
   (string-append "mirror://gnu/coreutils/coreutils-" version ".tar.xz")
   checksum))

(define-public coreutils-8.26
  (coreutils-at-version
   coreutils-8.27
   "8.26"
   "13lspazc7xkviy93qz7ks9jv4sldvgmwpq36ghrbrqpq93br8phm"))

(define (with-patches base . patches)
  (package
    (inherit base)
    (source
     (origin
       (inherit (package-source base))
       (patches (append (origin-patches (package-source base))
                        (map search-patch patches)))))))

(define-public coreutils-8.26-sans-4954f79
  (with-patches (package
                  (inherit coreutils-8.26)
                  (version "8.26-sans-4954f79"))
                "patches/bugs/coreutils-unfix-bug-25003.patch"))

(define-public coreutils-8.25
  (with-patches
   (coreutils-at-version
    coreutils-8.27
    "8.25"
    "11yfrnb94xzmvi4lhclkcmkqsbhww64wf234ya1aacjvg82prrii")
   "patches/coreutils-gnulib-glibc-2.25.patch"))

(define-public coreutils-8.23
  (coreutils-at-version
    coreutils-8.25
    "8.23"
    "0bdq6yggyl7nkc2pbl6pxhhyx15nyqhz3ds6rfn448n6rxdwlhzc"))

(define-public coreutils-with-make-prime-list-8.23
  (let ((base coreutils-8.23))
    (package
      (inherit base)
      (name "coreutils-with-make-prime-list")
      (arguments
        (substitute-keyword-arguments arguments
          ((#:phases phases #~%standard-phases)
           #~(modify-phases #$phases
              (add-after 'install 'install-make-prime-list
               (lambda* (#:key outputs #:allow-other-keys)
                 (install-file
                  "src/make-prime-list"
                  (string-append (assoc-ref outputs "out") "/bin")))))))))))

(define-public coreutils-with-asan-8.27 (with-asan coreutils-8.27))
(define-public coreutils-with-asan-8.26-sans-4954f79
  (with-asan coreutils-8.26-sans-4954f79))
(define-public coreutils-with-asan-8.25 (with-asan coreutils-8.25))
(define-public coreutils-with-make-prime-list-with-asan-8.23
  (with-asan coreutils-with-make-prime-list-8.23))

(define-public coreutils-static-8.27 (static coreutils-8.27))
(define-public coreutils-static-8.26-sans-4954f79
  (static coreutils-8.26-sans-4954f79))
(define-public coreutils-static-8.25 (static coreutils-8.25))
(define-public coreutils-with-make-prime-list-static-8.23
  (static coreutils-with-make-prime-list-8.23))

(define-public htslib-1.19
  (package
    (inherit htslib)
    (version "1.19")
    (source
     (origin
       (inherit (package-source htslib))
       (uri (string-append
             "https://github.com/samtools/htslib/releases/download/"
             version "/htslib-" version ".tar.bz2"))
       (sha256
        (base32 "0dh79lwpspwwfbkmllrrhbk8nkvlfc5b5ib4d0xg5ld79w6c8lc7"))))
    (arguments
     (substitute-keyword-arguments arguments
       ((#:phases phases #~%standard-phases)
        #~(modify-phases #$phases
            (add-after 'build 'build-fuzzer
              (lambda _
                (invoke
                 "make"
                 "CFLAGS=-g -O3 -DFUZZING_BUILD_MODE_UNSAFE_FOR_PRODUCTION"
                 (string-append "LDFLAGS=-no-pie "
                                #$(local-file "aux/run-libfuzzer-test.c"))
                 "test/fuzz/hts_open_fuzzer")))
            (add-after 'install 'install-fuzzer
              (lambda _
               (install-file "test/fuzz/hts_open_fuzzer"
                             (in-vicinity #$output "bin"))))))))))

(define-public htslib-1.10.2
  (package
    (inherit htslib-1.19)
    (version "1.10.2")
    (source
     (origin
       (method url-fetch)
       (uri (string-append
             "https://github.com/samtools/htslib/releases/download/"
             version "/htslib-" version ".tar.bz2"))
       (sha256
        (base32 "0f8rglbvf4aaw41i2sxlpq7pvhly93sjqiz0l4q3hwki5zg47dg3"))))))

(define (jasper-at-version version checksum)
  (package
    (inherit jasper)
    (version version)
    (source (origin
              (method url-fetch)
              (uri (string-append "https://www.ece.uvic.ca/~frodo/jasper"
                                  "/software/jasper-" version ".tar.gz"))
              (sha256 (base32 checksum))
              (patches (search-patches
                        "patches/jasper-no-define-int-types.patch"))))
    (build-system gnu-build-system)
    (inputs (list ijg-libjpeg))))

(define-public jasper-1.900.19
  (jasper-at-version "1.900.19"
                     "0dm3k0wdny3s37zxm9s9riv46p69c14bnn532fv6cv5b6l1b0pwb"))

(define-public jasper-with-ubsan-1.900.19
  (with-ubsan jasper-1.900.19))

(define-public jasper-1.900.5
  (with-patches
   (jasper-at-version "1.900.5"
                      "1fvy4ngc6064g128q4484qpinsn05y9qw6lrccc4czhalla2w26m")
   "patches/jasper-lint.patch"))

(define-public jasper-1.900.3
  (with-patches
   (jasper-at-version "1.900.3"
                      "106xwiyn40k5yrnny198mzscvyd18rza9clhd2nl6xvcsz73swrn")
   "patches/jasper-lint.patch"
   "patches/jasper-sanitized-bmp.patch"))

(define-public jasper-static-1.900.19 (static jasper-1.900.19))
(define-public jasper-static-1.900.5 (static jasper-1.900.5))
(define-public jasper-static-1.900.3 (static jasper-1.900.3))

(define-public jq-1.7.1
  (package
    (inherit jq)
    (version "1.7.1")
    (source
     (origin
       (method url-fetch)
       (uri (string-append "https://github.com/jqlang/jq"
                           "/releases/download/jq-" version
                           "/jq-" version ".tar.gz"))
       (sha256 (base32 "1hl0wppdwwrqf3gzg3xwc260s7i1br2lnc97zr1k8bpx56hrr327"))
       (modules '((guix build utils)))
       (snippet #~(delete-file-recursively "modules"))))))

(define-public jq-1.7.0
  (package
    (inherit jq-1.7.1)
    (version "1.7.0")
    (source
     (origin
       (inherit (package-source jq-1.7.1))
       (uri (string-append "https://github.com/jqlang/jq"
                           "/releases/download/jq-1.7/jq-1.7.tar.gz"))
       (sha256
        (base32 "0qnv8k9x8i6i24n9vx3cxgw0yjj1411silc4wksfcinrfmlhsaj0"))))))

(define-public jq-static-1.7.1 (static jq-1.7.1))
(define-public jq-static-1.7.0 (static jq-1.7.0))
(define-public jq-with-asan-1.7.1 (with-asan jq-1.7.1))
(define-public jq-with-asan-1.7.0 (with-asan jq-1.7.0))
(define-public jq-with-ubsan-1.7.1 (with-ubsan jq-1.7.1))
(define-public jq-with-ubsan-1.7.0 (with-ubsan jq-1.7.0))

(define-public lame-3.99.5
  (package
    (inherit lame)
    (version "3.99.5")
    (source
     (origin
       (method url-fetch)
       (uri "mirror://sourceforge/lame/lame/3.99/lame-3.99.5.tar.gz")
       (sha256
        (base32 "1zr3kadv35ii6liia0bpfgxpag27xcivp571ybckpbz4b10nnd14"))))))

(define-public lame-static-3.99.5 (static lame-3.99.5))

(define (leptonica-at-version version checksum)
  (at-version
   (package/inherit leptonica
     (arguments
      (substitute-keyword-arguments arguments
        ((#:make-flags flags #~'())
         #~(cons* "fuzzers"
                  (string-append "LIB_FUZZING_ENGINE=-lz "
                                 #$(local-file "aux/run-libfuzzer-test.c"))
                  #$flags))
        ((#:phases phases #~%standard-phases)
         #~(modify-phases #$phases
             (add-after 'unpack 'disable-broken-fuzzer
               (lambda _
                 (substitute* "Makefile.am"
                   ((".*boxfunc5_fuzzer.*") ""))))
             (add-after 'install 'install-fuzz-reproducer
               (lambda _
                 (for-each
                  (lambda (fuzzer)
                    (copy-file
                     fuzzer (string-append
                             #$output "/bin/" (basename fuzzer))))
                  (find-files "." "_fuzzer$")))))))))
   version
   (git-reference (url "https://github.com/DanBloomberg/leptonica")
                  (commit version))
   checksum))

(define-public leptonica-1.84.1
  (leptonica-at-version
   "1.84.1" "0b4ikf1p2ll4310n4dg5lg0b79wys71fb6nj22i7pz17wjdma0j8"))

(define-public leptonica-1.82.0
  (leptonica-at-version
   "1.82.0" "0c96df961zbm8cr27jvkqx5vcn1x8rvrkpaji3yj7hk4i2yp0hh9"))

(define (libarchive-at-version version checksum)
  (at-version
   libarchive
   version
   (string-append "https://libarchive.org/downloads/libarchive-"
                  version ".tar.xz")
   checksum))

(define-public libarchive-3.7.7
  (libarchive-at-version
   "3.7.7" "1vps57mrpqmrk4zayh5g5amqfq7031s5zzkkxsm7r71rqf1wv6l7"))

(define-public libarchive-3.7.6
  (libarchive-at-version
   "3.7.6" "181vzmvd8y53rhsk788p4kvijqcsrcs18hnqghgfp8jx335zsbha"))

(define-public libarchive-3.4.1
  (libarchive-at-version
   "3.4.1" "1xs2c3fsss1g2a6yzip98j9bl93pxd3gqwr4ivh2fc6c10py115v"))

(define-public libarchive-3.2.0
  (libarchive-at-version
   "3.2.0" "11xabdpmvdmcdkidigmqh4ymhra95lr7ipcys4hdq0gzf7ylbkkv"))

(define-public libarchive-with-asan-3.7.7 (with-asan libarchive-3.7.7))
(define-public libarchive-with-asan-3.4.1 (with-asan libarchive-3.4.1))
(define-public libarchive-with-ubsan-3.2.0 (with-ubsan libarchive-3.2.0))

(define-public libarchive-static-3.7.7 (static libarchive-3.7.7))
(define-public libarchive-static-3.7.6 (static libarchive-3.7.6))
(define-public libarchive-static-3.4.1 (static libarchive-3.4.1))
(define-public libarchive-static-3.2.0 (static libarchive-3.2.0))

(define (libdwarf-at-version version checksum)
  (at-version
   (package/inherit libdwarf
     (arguments
      (substitute-keyword-arguments arguments
        ((#:phases phases #~%standard-phases)
         #~(modify-phases #$phases
             (add-after 'install 'install-fuzz-reproducer
               (lambda _
                 (for-each
                  (lambda (fuzzer)
                    (invoke #$(cc-for-target) "-g" "-O3"
                            "-Isrc/lib/libdwarf"
                            #$(local-file "aux/run-libfuzzer-test.c")
                            fuzzer "src/lib/libdwarf/.libs/libdwarf.a"
                            "-o" (string-append
                                  #$output "/bin/dwarf_"
                                  (basename fuzzer ".c"))))
                  (find-files "fuzz" "^fuzz_.*\\.c$")))))))))
   version
   (git-reference (url "https://github.com/davea42/libdwarf-code")
                  (commit (string-append "v" version)))
   checksum))

(define-public libdwarf-0.9.1
  (libdwarf-at-version
   "0.9.1" "0k87krg3q2q4656b6x2n8j1fvyx69ivbnffinpacxf5hmkf5ghyq"))

(define-public libdwarf-0.8.0
  (libdwarf-at-version
   "0.8.0-fixedtag" "04z1rc5hasqr3jcm6pn3hwms4l6gxb6nj1m3is8kpiwyfc0czsgm"))

(define-public libdwarf-0.7.0
  (libdwarf-at-version
   "0.7.0" "1fbl5a5rk5d1qnr7ml34hz5jacf8yqf47jrwq0917mhwknjs7yxh"))

(define-public libdwarf-0.6.0
  (libdwarf-at-version
   "0.6.0" "1yvkck95qazk6zc2pkm98ypv75mp5bpf2pdkq2p9yygyxj592lbn"))

(define (libjpeg-turbo-at-version base version checksum)
  (at-version
   base
   version
   (string-append "mirror://sourceforge/libjpeg-turbo/" version
                  "/libjpeg-turbo-" version ".tar.gz")
   checksum))

(define-public libjpeg-turbo-2.0.1
  (libjpeg-turbo-at-version
   libjpeg-turbo
   "2.0.1"
   "1zv6z093l3x3jzygvni7b819j7xhn6d63jhcdrckj7fz67n6ry75"))

(define-public libjpeg-turbo-1.5.3
  (libjpeg-turbo-at-version
   (package
     (inherit libjpeg-turbo)
     (build-system gnu-build-system)
     (arguments
      (substitute-keyword-arguments arguments
        ((#:configure-flags _) #~'())))) ;discard CMake flags
   "1.5.3"
   "08r5b5mywwrxv4axvq80dm31cklz81grczlzlxr2xqa6pgi90j5j"))

(define-public libjpeg-turbo-1.5.2
  (libjpeg-turbo-at-version
   libjpeg-turbo-1.5.3
   "1.5.2"
   "0a5m0psfp5952y5vrcs0nbdz1y9wqzg2ms0xwrx752034wxr964h"))

(define-public libjpeg-turbo-1.2.0
  (libjpeg-turbo-at-version
   libjpeg-turbo-1.5.3
   "1.2.0"
   "13pra36wn2djw2aq5vvbaf81m9jxdjixvpd8bw71nni9n6lv57b2"))

(define-public libjpeg-turbo-with-asan-2.0.1 (with-asan libjpeg-turbo-2.0.1))
(define-public libjpeg-turbo-with-asan-1.5.3 (with-asan libjpeg-turbo-1.5.3))
(define-public libjpeg-turbo-with-asan-1.2.0 (with-asan libjpeg-turbo-1.2.0))

(define-public libjpeg-turbo-static-2.0.1
  (package/inherit libjpeg-turbo-2.0.1
    (name "libjpeg-turbo-static")
    (arguments
     (substitute-keyword-arguments arguments
       ((#:configure-flags flags #~'())
        #~(cons "ENABLE_SHARED=false" #$flags))))))

(define-public libjpeg-turbo-static-1.5.3 (static libjpeg-turbo-1.5.3))
(define-public libjpeg-turbo-static-1.5.2 (static libjpeg-turbo-1.5.2))
(define-public libjpeg-turbo-static-1.2.0 (static libjpeg-turbo-1.2.0))

(define-public libming-0.4.8
  (package
    (name "libming")
    (version "0.4.8")
    (source (origin
              (method git-fetch)
              (uri (git-reference
                    (url "https://github.com/libming/libming")
                    (commit "ming-0_4_8")))
              (sha256
               (base32 "0bky2spbzrlrwrj6pg8k0mn3zm1jjnyyj2b0whv29j469hpjfn5m"))
              (file-name (git-file-name name version))
              (patches (search-patches
                         "patches/libming-parallel-make.patch"))))
    (build-system gnu-build-system)
    (arguments (list #:make-flags #~'("CFLAGS=-O2 -g -fcommon")
                     #:tests? #f))
    (native-inputs (list autoconf automake bison flex libtool pkgconf swig))
    (inputs (list freetype giflib libpng))
    (synopsis "SWF output library")
    (description "Ming is a Flash (SWF) output library.
It can be used from PHP, Perl, Ruby, Python, C, C++ and Java.")
    (home-page "https://github.com/libming/libming")
    (license (list license:lgpl2.1+ license:gpl2+))))

(define-public libming-with-asan-0.4.8
  (with-asan libming-0.4.8))

(define (libming-at-version base version checksum)
  (at-version
   base
   version
   (git-reference
    (url "https://github.com/libming/libming")
    (commit (string-append "ming-"
                           (string-map (lambda (char)
                                         (if (eq? char #\.) #\_ char))
                                       version))))
   checksum))

(define-public libming-0.4.7
  (libming-at-version
   libming-0.4.8
   "0.4.7"
   "17ngz1n1mnknixzchywkhbw9s3scad8ajmk97gx14xbsw1603gd2"))

(define-public libming-static-0.4.8 (static libming-0.4.8))
(define-public libming-static-0.4.7 (static libming-0.4.7))

(define (libmobi-at-version version checksum)
  (package
    (inherit libmobi)
    (name "libmobi")
    (version version)
    (source
     (origin
       (method git-fetch)
       (uri (git-reference
             (url "https://github.com/bfabiszewski/libmobi")
             (commit (string-append "v" version))))
       (file-name (git-file-name name version))
       (sha256 (base32 checksum))
       (modules '((guix build utils)))
       (snippet #~(substitute* "src/opf.c" ;for libmobi<0.12 & libxml2>=2.12
                    (("#include <libxml/encoding\\.h>" prev)
                     (string-append prev "\n#include <libxml/parser.h>"))))))))

(define-public libmobi-0.10
  (libmobi-at-version
   "0.10" "0arkr43z07kh2jll919h03clcsfpvhppvc3xn19lakrfgpmi6faw"))

(define-public libmobi-0.7
  (libmobi-at-version
   "0.7" "0mwh435r8p1n0r3q1l0c0agaj3r3fq3bb3sx7sfvpycri88rdx4g"))

(define-public libmobi-0.6
  (libmobi-at-version
   "0.6" "0yps72cm609xn2k7alflkdhp9kgr1w7zzyxjygz0n1kqrdcplihh"))

(define-public libmobi-static-0.10 (static libmobi-0.10))
(define-public libmobi-static-0.7 (static libmobi-0.7))
(define-public libmobi-static-0.6 (static libmobi-0.6))

(define-public libmobi-with-asan-0.10 (with-asan libmobi-0.10))
(define-public libmobi-with-asan-0.7 (with-asan libmobi-0.7))
(define-public libmobi-with-asan-0.6 (with-asan libmobi-0.6))

(define-public libredwg-0.13.3
  (package
    (inherit libredwg)
    (version "0.13.3")
    (source
     (origin
       (method url-fetch)
       (uri (string-append "mirror://gnu/libredwg/libredwg-"
                           version ".tar.xz"))
       (sha256
        (base32 "0vl1x20zw4nafw86f98w5i5sry7krvj20igzh6j7fivlibkzdwc3"))))))

(define (libredwg-at-version version checksum)
  (at-version
   (package/inherit libredwg
     (arguments
      (substitute-keyword-arguments arguments
        ((#:configure-flags _)
         #~'("--disable-bindings"
             "CFLAGS=-Wno-error=implicit-function-declaration"))
        ((#:phases phases #~%standard-phases)
         #~(modify-phases #$phases
             (add-after 'install 'install-fuzz-reproducer
               (lambda _
                 (invoke #$(cc-for-target) "-g" "-O3"
                         "-Iinclude" "-Isrc"
                         #$(local-file "aux/run-libfuzzer-test.c")
                         "examples/llvmfuzz.c" "src/.libs/libredwg.a" "-lm"
                         "-o" (in-vicinity #$output "bin/dwgfuzz"))))))
        ((#:tests? _ #t)
         #f))))
   version
   (string-append "mirror://gnu/libredwg/libredwg-" version ".tar.xz")
   checksum))

(define-public libredwg-0.12.5
  (libredwg-at-version
   "0.12.5" "1gginbl76vmpccjwx93cmg8ibap8l40swly3bjv7rhmdwv6ikpnk"))

(define-public libredwg-0.12.4
  (libredwg-at-version
   "0.12.4" "05v5k8fkx4z1p81x9kna7nlzmyx09dn686rj2zprnkf337qmg24i"))

(define-public libredwg-0.12.3
  (libredwg-at-version
   "0.12.3" "1vhm3r3zr8hh0jbvv6qdykh1x14r4c1arl1qj48i4cx2dd3366mk"))

(define-public libredwg-static-0.13.3 (static libredwg-0.13.3))
(define-public libredwg-static-0.12.3 (static libredwg-0.12.3))

(define-public libtiff-4.0.7
  (package
    (inherit libtiff)
    (version "4.0.7")
    (source (origin
              (method url-fetch)
              (uri (string-append "ftp://download.osgeo.org/libtiff/tiff-"
                                  version ".tar.gz"))
              (sha256
               (base32
                "06ghqhr4db1ssq0acyyz49gr8k41gzw6pqb6mbn5r7jqp77s4hwz"))))
    (outputs '("out"))))

(define (libtiff-at-version base version checksum)
  (at-version
   base
   version
   (string-append
    "ftp://ftp.remotesensing.org/pub/libtiff/tiff-" version ".tar.gz")
   checksum))

(define-public libtiff-4.0.6
  (libtiff-at-version
   libtiff-4.0.7
   "4.0.6"
   "136nf1rj9dp5jgv1p7z4dk0xy3wki1w0vfjbk82f645m0w4samsd"))

(define-public libtiff-4.0.3
  (libtiff-at-version
   libtiff-4.0.7
   "4.0.3"
   "0wj8d1iwk9vnpax2h29xqc2hwknxg3s0ay2d5pxkg59ihbifn6pa"))

(define-public libtiff-with-asan-4.0.7 (with-asan libtiff-4.0.7))
(define-public libtiff-with-asan-4.0.6 (with-asan libtiff-4.0.6))
(define-public libtiff-with-ubsan-4.0.7 (with-ubsan libtiff-4.0.7))
(define-public libtiff-static-4.0.7 (static libtiff-4.0.7))
(define-public libtiff-static-4.0.6 (static libtiff-4.0.6))
(define-public libtiff-static-4.0.3 (static libtiff-4.0.3))

(define (with-ubsan-float-cast-overflow base)
  (package
    (inherit base)
    (name (string-append (package-name base)
                         "-with-ubsan-float-cast-overflow"))
    (arguments
     (case (build-system-name (package-build-system base))
       ((gnu)
        (substitute-keyword-arguments arguments
          ((#:make-flags flags #~'())
           (with-imported-modules '((loftix transform))
             #~((@ (loftix transform) append-make-flag)
                #$flags
                `(("CFLAGS"
                   ,(string-append
                     "-fsanitize=float-cast-overflow"
                     " -fno-sanitize-recover=float-cast-overflow")
                   "-O2 -g")
                  ("LDFLAGS" "-fsanitize=float-cast-overflow")))))
          ((#:tests? _ #f)
           #f)))))))

(define-public libtiff-with-ubsan-float-cast-overflow-4.0.7
  (with-ubsan-float-cast-overflow libtiff-4.0.7))

(define (libxml2-at-version version checksum)
  (at-version
   (package
     (inherit libxml2)
     (source (origin (inherit (package-source libxml2))
                     (patches '())))
     ;; $XML_CATALOG_FILES lists 'catalog.xml' files found in under the 'xml'
     ;; sub-directory of any given package.
     (native-search-paths (list (search-path-specification
                                 (variable "XML_CATALOG_FILES")
                                 (separator " ")
                                 (files '("xml"))
                                 (file-pattern "^catalog\\.xml$")
                                 (file-type 'regular))))
     (search-paths native-search-paths))
   version
   (string-append "ftp://xmlsoft.org/libxml2/libxml2-" version ".tar.gz")
   checksum))

(define-public libxml2-2.9.4
  (libxml2-at-version
   "2.9.4" "0g336cr0bw6dax1q48bblphmchgihx9p1pjmxdnrd6sh3qci3fgz"))

(define-public libxml2-2.9.3
  (libxml2-at-version
   "2.9.3" "0bd17g6znn2r98gzpjppsqjg33iraky4px923j3k8kdl8qgy7sad"))

(define-public libxml2-2.9.0
  (libxml2-at-version
   "2.9.0" "10ib8bpar2pl68aqksfinvfmqknwnk7i35ibq6yjl8dpb0cxj9dd"))

(define-public libxml2-with-asan-2.9.3 (with-asan libxml2-2.9.3))
(define-public libxml2-with-asan-2.9.0 (with-asan libxml2-2.9.0))
(define-public libxml2-static-2.9.4 (static libxml2-2.9.4))
(define-public libxml2-static-2.9.3 (static libxml2-2.9.3))
(define-public libxml2-static-2.9.0 (static libxml2-2.9.0))

(define (matio-at-version version checksum)
  (package
    (inherit matio)
    (name "matio")
    (version version)
    (source
     (origin
       (method git-fetch)
       (uri (git-reference
             (url "https://github.com/tbeu/matio")
             (commit (string-append "v" version))))
       (file-name (git-file-name name version))
       (sha256 (base32 checksum))))
    (arguments
     (substitute-keyword-arguments arguments
       ((#:tests? _ #f)
        #f)
       ((#:phases phases #~%standard-phases)
        #~(modify-phases #$phases
            (add-after 'install 'install-fuzz-reproducer
              (lambda _
                (invoke #$(cc-for-target) "-g" "-O2" "-Isrc" "-Iossfuzz"
                        #$(local-file "aux/matio-read.cc")
                        "src/.libs/libmatio.a" "-lhdf5" "-lz"
                        "-o" (in-vicinity #$output "bin/matio-read"))))))))
    (native-inputs (modify-inputs native-inputs
                     (append autoconf automake libtool)))))

(define-public matio-1.5.23
  (matio-at-version
   "1.5.23" "1pd1isxdvvp32i4yj0rfgfcd1qzxing5d5f0mwvwgp5d3gq8nm79"))

(define-public matio-1.5.19
  (matio-at-version
   "1.5.19" "1lsqh2lj8a4ww48dv2i0vybbjs99nb34x0m1ydqh8xq8ng3jb0rs"))

(define-public matio-1.5.17
  (let ((commit "f03c68d37f33bb7c979ffcc33d5bb6a82816a955")
        (revision "26"))
    (package
      (inherit matio-1.5.19)
      (name "matio")
      (version (git-version "1.5.17" revision commit))
      (source
       (origin
         (method git-fetch)
         (uri (git-reference
               (url "https://github.com/tbeu/matio")
               (commit commit)))
         (file-name (git-file-name name version))
         (sha256
          (base32 "0yr9c36pcyhqhlk061azyfgl8qdwkh08q6xafqqnb5mg2jmj6mha"))))
      (inputs (modify-inputs inputs
                (replace "hdf5" hdf5-1.10))))))

(define (mruby-at-version version checksum)
  (at-version
   (package/inherit mruby
     (arguments
      (substitute-keyword-arguments arguments
        ((#:phases phases #~%standard-phases)
         #~(modify-phases #$phases
             (add-after 'install 'install-fuzzers
               (lambda _
                 (invoke "clang" "-Iinclude" "-Ibuild/host/include"
                         "-fsanitize=fuzzer-no-link" "oss-fuzz/mruby_fuzzer.c"
                         "-no-pie" "build/host/lib/libmruby.a"
                         #$(local-file "aux/run-libfuzzer-test.c")
                         "-o" (in-vicinity #$output "bin/mruby-fuzzer"))))))))
     (native-inputs (modify-inputs native-inputs
                      (append clang))))
   version
   (git-reference (url "https://github.com/mruby/mruby")
                  (commit version))
   checksum))

(define-public mruby-3.2.0
  (mruby-at-version
   "3.2.0" "0c0scaqbnywrd9z1z4rnnj345rjc3vbklszm0rc6y6rzx1cxnsij"))

(define-public mruby-3.1.0
  (mruby-at-version
   "3.1.0" "0gnzip7qfadnl0r1k8bpc9a6796sy503h77ggds02wrz7mpq32nf"))

(define-public mruby-3.0.0
  (mruby-at-version
   "3.0.0" "0izbbcdva7zvh00895yznxpwrfn6i84cgqv1ayzccf0si9kbnwhb"))

(define-public mujs-1.0.5
  (package
    (inherit mujs)
    (name "mujs")
    (version "1.0.5")
    (source
     (origin
      (method git-fetch)
      (uri (git-reference
            (url "https://codeberg.org/ccxvii/mujs")
            (commit version)))
      (file-name (git-file-name name version))
      (sha256
       (base32 "0pkv26jxwgv5ax0ylfmi4h96h79hj4gvr95218ns8wngnmgr1ny6"))))))

(define-public mupdf-1.12.0
  (package
    (inherit mupdf)
    (name "mupdf")
    (version "1.12.0")
    (source
     (origin
       (method url-fetch)
       (uri (string-append "https://mupdf.com/downloads/archive/"
                           "mupdf-" version "-source.tar.xz"))
       (sha256
        (base32 "0b9j0gqbc3jhmx87r6idcsh8lnb30840c3hyx6dk2gdjqqh3hysp"))))
    (arguments
     (list #:tests? #f                  ;no check target
           #:make-flags #~(list "CC=gcc" "XCFLAGS=-fpic"
                                "HAVE_GLUT=no" "HAVE_X11=no" "HAVE_CURL=no"
                                (string-append "prefix=" #$output))
           #:phases #~(modify-phases %standard-phases
                        (delete 'configure))))
    (native-inputs (list pkg-config))
    (inputs '())))

(define-public mupdf-with-asan-1.12.0 (with-asan mupdf-1.12.0))

(define-public potrace-1.11
  (package
    (inherit potrace)
    (name "potrace")
    (version "1.11")
    (source (origin
              (method url-fetch)
              (uri (string-append "mirror://sourceforge/potrace/potrace-"
                                  version ".tar.gz"))
              (sha256
                (base32
                  "1bbyl7jgigawmwc8r14znv8lb6lrcxh8zpvynrl6s800dr4yp9as"))))
    ;; Tests are failing on newer Ghostscript versions
    (native-inputs '())
    (arguments '(#:tests? #f))))

(define-public radare2-6.0.4
  (package
    (inherit radare2)
    (name "radare2")
    (version "6.0.4")
    (source
     (origin
       (method git-fetch)
       (uri (git-reference
             (url "https://github.com/radareorg/radare2")
             (commit version)))
       (file-name (git-file-name name version))
       (sha256 (base32 "177p529f8bk7ggxk0jb88aa6nfyay9gjnjgl1q1dgv7ny1044k07"))
       (patches
        (search-patches "patches/radare2-6.0-unbundle-sdb.patch"
                        "patches/radare2-6.0-unbundle-qjs.patch"))))
    (arguments
     (substitute-keyword-arguments arguments
       ((#:configure-flags _)
        #~'("-Duse_libuv=true"
            "-Duse_ssl=true"
            "-Duse_sys_capstone=true"
            "-Duse_sys_lz4=true"
            "-Duse_sys_magic=true"
            "-Duse_sys_openssl=true"
            "-Duse_sys_xxhash=true"
            "-Duse_sys_zip=true"
            "-Duse_sys_zlib=true"))
       ((#:phases phases #~%standard-phases)
        #~(modify-phases #$phases
            (add-after 'unpack 'patch-compat
              (lambda _
                (substitute* '("libr/anal/class.c"
                               "libr/anal/sign.c"
                               "libr/core/panels.c")
                  (("sdb_remove") "sdb_unset"))
                (substitute* "libr/lang/p/qjs.c"
                  (("JS_IsError \\(ctx, ") "JS_IsError ("))))))))
    (inputs (modify-inputs inputs (delete "zycore" "zydis")))))

(define-public radare2-5.3.1
  (package
    (inherit radare2-6.0.4)
    (name "radare2")
    (version "5.3.1")
    (source
     (origin
       (method git-fetch)
       (uri (git-reference
             (url "https://github.com/radareorg/radare2")
             (commit version)))
       (file-name (git-file-name name version))
       (sha256
        (base32 "108ixarvm6vzkqrlfc86cvnm94m2kwl6kcmr914sph2pjhdiwbsm"))))
    (build-system gnu-build-system)
    (arguments
     (list
      #:configure-flags #~'("--with-openssl"
                            "--with-rpath"
                            "--with-syscapstone"
                            "--with-sysmagic"
                            "--with-syszip"
                            "--with-sysxxhash")
      #:make-flags #~(list (string-append "CC=" #$(cc-for-target)))
      #:phases #~(modify-phases %standard-phases
                   (add-before 'configure 'mklibdir
                     (lambda _ (mkdir-p (string-append #$output "/lib")))))
      #:tests? #f))                     ;tests require git and network access
    (native-inputs (list pkg-config))
    (inputs (list capstone libuv libzip openssl zip zlib))))

(define-public radare2-with-asan-5.3.1 (with-asan radare2-5.3.1))

(define-public wasm3-0.5.0
  (package
    (inherit wasm3)
    (name "wasm3")
    (version "0.5.0")
    (source
     (origin
       (method git-fetch)
       (uri (git-reference
             (url "https://github.com/wasm3/wasm3")
             (commit (string-append "v" version))))
       (file-name (git-file-name name version))
       (sha256
        (base32 "07zzmk776j8ydyxhrnnjiscbhhmz182a62r6aix6kfk5kq2cwia2"))))))

(define-public zziplib-0.13.62
  (package
    (inherit zziplib)
    (name "zziplib")
    (version "0.13.62")
    (source
     (origin
       (method url-fetch)
       (uri (string-append "mirror://sourceforge/zziplib/zziplib13/"
                           version "/zziplib-" version ".tar.bz2"))
       (sha256
        (base32 "0nsjqxw017hiyp524p9316283jlf5piixc1091gkimhz38zh7f51"))))
    (build-system gnu-build-system)
    (inputs (list zlib))
    (native-inputs (list perl pkg-config python-2.7 zip))
    ;; Since test files are created on the fly
    (arguments '(#:parallel-tests? #f))))

(define-public zziplib-with-asan-0.13.62 (with-asan zziplib-0.13.62))
(define-public zziplib-static-0.13.62 (static zziplib-0.13.62))
