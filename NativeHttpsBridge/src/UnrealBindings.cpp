#include "HttpsClientC.h"

#if defined(BT_USE_FULL_CORE_HEADERS)
#include "Core.h"
#else
#include "UnrealBridgeAbi.h"
#endif

// The script class inherits its constructor from BTHttpsBridge. These thunks
// do not access native object fields or call through this.
class UBTNativeHttpsRequest : public UObject {
public:
    DECLARE_FUNCTION(execBeginRequest)
    DECLARE_FUNCTION(execPollRequest)
    DECLARE_FUNCTION(execCancelRequest)
};

namespace {
bool ascii(const FString& value, char* out, int limit) {
    if (value.Len() > limit) return false;
    const TCHAR* chars = *value;
    for (int i = 0; i < value.Len(); ++i) {
        if (chars[i] < 32 || chars[i] > 126) return false;
        out[i] = static_cast<char>(chars[i]);
    }
    out[value.Len()] = 0;
    return true;
}
}

void UBTNativeHttpsRequest::execBeginRequest(FFrame& Stack, RESULT_DECL) {
    P_GET_STR(url);
    P_GET_STR(body);
    P_GET_STR(key);
    P_FINISH;
    INT handle = 0;
    char u[513], b[2049], k[65];
    if (ascii(url, u, 512) && ascii(body, b, 2048) && ascii(key, k, 64))
        handle = bt_https_begin(u, b, k);
    *(INT*)Result = handle;
}

void UBTNativeHttpsRequest::execPollRequest(FFrame& Stack, RESULT_DECL) {
    P_GET_INT(handle);
    P_FINISH;
    char reply[2100];
    TCHAR wide[2100];
    bt_https_poll(handle, reply, sizeof(reply));
    int i = 0;
    for (; reply[i] && i < 2099; ++i) wide[i] = static_cast<unsigned char>(reply[i]);
    wide[i] = 0;
    *(FString*)Result = wide;
}

void UBTNativeHttpsRequest::execCancelRequest(FFrame& Stack, RESULT_DECL) {
    P_GET_INT(handle);
    P_FINISH;
    bt_https_cancel(handle);
}

// UFunction::Bind resolves unnumbered natives by these exported names.
// No global native indices are reserved.
#if defined(_WIN32)
#define BRIDGE_EXPORT __declspec(dllexport)
#else
#define BRIDGE_EXPORT __attribute__((visibility("default")))
#endif
extern "C" {
BRIDGE_EXPORT Native intUBTNativeHttpsRequestexecBeginRequest = (Native)&UBTNativeHttpsRequest::execBeginRequest;
BRIDGE_EXPORT Native intUBTNativeHttpsRequestexecPollRequest = (Native)&UBTNativeHttpsRequest::execPollRequest;
BRIDGE_EXPORT Native intUBTNativeHttpsRequestexecCancelRequest = (Native)&UBTNativeHttpsRequest::execCancelRequest;
}
