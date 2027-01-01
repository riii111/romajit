// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Meltype Contributors
// Modified 2027-01-01 by Romajit contributors
int offline_open(const char *path, const char *userPath);
char *offline_read(const char *input);
char *offline_candidates(const char *input);
void offline_free(char *output);
int offline_terminal_prose(const char *line);
char *offline_preview(const char *input);
char *offline_edit_tail(const char *input, int adjusted);
char *offline_kana_candidates(const char *input);
char *offline_form(const char *input, int form, int isReading);
