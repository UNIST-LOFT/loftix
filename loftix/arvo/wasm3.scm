;;; ARVO vulnerable version of wasm3
;;;
;;; SPDX-FileCopyrightText: 2026 UNIST Lab of Software
;;; SPDX-License-Identifier: GPL-3.0-or-later

(define-module (loftix arvo wasm3)
  #:use-module (gnu packages web)
  #:use-module (guix packages)
  #:use-module (loftix arvo)
  #:export (wasm3-0.5.0
            wasm3-static-0.5.0
            wasm3-with-asan-0.5.0))

(define-public wasm3-0.5.0
  (package
    (inherit wasm3)
    (version "0.5.0")
    (source
     (arvo-git-origin "wasm3" version "https://github.com/wasm3/wasm3"
                      "6b8bcb1e07bf26ebef09a7211b0a37a446eafd52"
                      "07zzmk776j8ydyxhrnnjiscbhhmz182a62r6aix6kfk5kq2cwia2"))))

(define-public wasm3-static-0.5.0
  (arvo-non-pie-static wasm3-0.5.0))

(define-public wasm3-with-asan-0.5.0
  (arvo-with-asan wasm3-0.5.0))
