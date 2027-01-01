// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Meltype Contributors
int offline_open(const char *path);
char *offline_read(const char *input);
char *offline_candidates(const char *input);
void offline_free(char *output);
int offline_terminal_prose(const char *line);
char *offline_preview(const char *input);
char *offline_edit_tail(const char *input, int adjusted);
char *offline_kana_candidates(const char *input);
char *offline_form(const char *input, int form, int isReading);
