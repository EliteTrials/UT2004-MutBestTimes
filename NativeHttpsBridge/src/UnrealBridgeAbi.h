#pragma once

// Narrow ABI declarations for the UT2004 Core types used by this bridge.
// Derived from Core/Inc/UnStack.h, UnTemplate.h and Core.h. No engine
// implementation is linked into this module. Verify against the target build.
#if defined(_WIN32)
#define BT_CORE_API __declspec(dllimport)
#else
#define BT_CORE_API
#endif

using INT = int;
#if defined(BT_UT_LINUX_3374)
// OldUnreal 3374 Linux uses the platform's 32-bit wchar_t for TCHAR.
using TCHAR = wchar_t;
static_assert(sizeof(INT) == 4 && sizeof(TCHAR) == 4, "Unexpected Linux 3374 ABI");
#else
using TCHAR = unsigned short;
static_assert(sizeof(INT) == 4 && sizeof(TCHAR) == 2, "Unexpected UT2004 ABI");
#endif
class UObject;

class FOutputDevice {
public:
    virtual void Serialize(const TCHAR*, int) = 0;
    virtual void Flush() {}
};

struct FFrame : FOutputDevice {
    void* Node;
    UObject* Object;
    unsigned char* Code;
    void* Locals;
    INT LineNum;
#if defined(BT_UT_LINUX_3374)
    void Step(UObject* context, void* const result);
#elif defined(BT_UT_FRAME_STEP_EXTRA)
    BT_CORE_API void Step(UObject* context, void* const result, unsigned long long reserved = 0);
#else
    BT_CORE_API void Step(UObject* context, void* const result);
#endif
};

class FArray {
protected:
    void* Data;
    INT ArrayNum;
    INT ArrayMax;
    BT_CORE_API void Realloc(INT elementSize);
public:
    FArray() : Data(nullptr), ArrayNum(0), ArrayMax(0) {}
};

class FString : public FArray {
public:
    FString() = default;
    ~FString() {
        if (Data) {
            ArrayNum = ArrayMax = 0;
            Realloc(sizeof(TCHAR));
        }
    }
    INT Len() const { return ArrayNum ? ArrayNum - 1 : 0; }
    const TCHAR* operator*() const { return static_cast<const TCHAR*>(Data); }
    FString& operator=(const TCHAR* value) {
        INT length = 0;
        while (value[length]) ++length;
        ArrayNum = ArrayMax = length ? length + 1 : 0;
        Realloc(sizeof(TCHAR));
        if (ArrayNum) {
            auto* dest = static_cast<TCHAR*>(Data);
            for (INT i = 0; i < ArrayNum; ++i) dest[i] = value[i];
        }
        return *this;
    }
private:
    FString(const FString&) = delete;
    FString& operator=(const FString&) = delete;
};

class UObject {};
using Native = void (UObject::*)(FFrame&, void* const);

#if defined(BT_UT_LINUX_3374)
// Step is inline in Core's headers. GNatives is exported without C++ mangling.
extern "C" Native GNatives[];
inline void FFrame::Step(UObject* context, void* const result) {
    const unsigned char opcode = *Code++;
    (context->*GNatives[opcode])(*this, result);
}
#endif

#define DECLARE_FUNCTION(name) void name(FFrame& Stack, void* const Result);
#define RESULT_DECL void* const Result
#define P_GET_STR(name) FString name; Stack.Step(Stack.Object, &name)
#define P_GET_INT(name) INT name = 0; Stack.Step(Stack.Object, &name)
#if defined(BT_UT_LINUX_3374)
#define P_FINISH do { Stack.Code++; } while (0)
#else
#define P_FINISH do { Stack.Code++; if (*Stack.Code == 0x42) Stack.Step(Stack.Object, nullptr); } while (0)
#endif
#define ARRAY_COUNT(array) (sizeof(array) / sizeof((array)[0]))
