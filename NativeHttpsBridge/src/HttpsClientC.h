#pragma once

// Keep C++ standard library types out of the Unreal ABI translation unit.
extern "C" {
int bt_https_begin(const char* url, const char* body, const char* key);
void bt_https_poll(int handle, char* output, int capacity);
void bt_https_cancel(int handle);
unsigned short* bt_https_poll_wide(int handle);
void bt_https_free_wide(unsigned short* value);
}
