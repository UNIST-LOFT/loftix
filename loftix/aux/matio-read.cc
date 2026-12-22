/*
 * Run one libFuzzer test input for MATIO
 *
 * SPDX-FileCopyrightText: 2026 Nguyễn Gia Phong
 * SPDX-License-Identifier: Apache-2.0
 */

#include <cstdio>
#include "matio_wrap.h"

int main(int argc, char **argv)
{
	if (argc != 2) {
		fprintf(stderr, "Usage: %s TEST_INPUT\n", argv[0]);
		return 1;
	}
	return MatioRead(argv[1]);
}
