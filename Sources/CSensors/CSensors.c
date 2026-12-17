#include "CSensors.h"

#include <CoreFoundation/CoreFoundation.h>
#include <IOKit/IOKitLib.h>
#include <dlfcn.h>
#include <math.h>
#include <mach/mach.h>
#include <stdio.h>
#include <string.h>

/* ------------------------------------------------------------------ */
/* IOHID temperature sensors (Apple Silicon)                          */
/* ------------------------------------------------------------------ */

typedef const void *VitalsHIDClient;
typedef const void *VitalsHIDService;
typedef const void *VitalsHIDEvent;

typedef VitalsHIDClient (*VitalsCreateClientFn)(CFAllocatorRef);
typedef int (*VitalsSetMatchingFn)(VitalsHIDClient, CFDictionaryRef);
typedef CFArrayRef (*VitalsCopyServicesFn)(VitalsHIDClient);
typedef CFTypeRef (*VitalsCopyPropertyFn)(VitalsHIDService, CFStringRef);
typedef VitalsHIDEvent (*VitalsCopyEventFn)(VitalsHIDService, int32_t, int32_t, int64_t);
typedef double (*VitalsGetFloatFn)(VitalsHIDEvent, int32_t);

#define VITALS_MAX_SENSORS 128
#define VITALS_EVENT_TYPE_TEMPERATURE 15
#define VITALS_TEMPERATURE_FIELD (VITALS_EVENT_TYPE_TEMPERATURE << 16)

/* Accepted services are stored next to their names: the raw IOHID service
   list contains sensors that are filtered out, so indices are not aligned. */
static char g_temp_names[VITALS_MAX_SENSORS][64];
static VitalsHIDService g_temp_services[VITALS_MAX_SENSORS];
static int g_temp_count = 0;
static int g_temp_loaded = 0;
static VitalsHIDClient g_hid_client = NULL;
static CFArrayRef g_hid_services = NULL;
static VitalsCopyEventFn g_copy_event = NULL;
static VitalsGetFloatFn g_get_float = NULL;

static int looks_like_temperature_sensor(const char *name) {
    return strstr(name, "tdie") != NULL ||
           strstr(name, "tdev") != NULL ||
           strstr(name, "MTR Temp") != NULL ||
           strstr(name, "Die Temp") != NULL ||
           strstr(name, "NAND") != NULL ||
           strstr(name, "gas gauge") != NULL;
}

static void load_temperature_sensors(void) {
    if (g_temp_loaded) {
        return;
    }
    g_temp_loaded = 1;

    void *handle = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY);
    if (handle == NULL) {
        return;
    }

    VitalsCreateClientFn create_client =
        (VitalsCreateClientFn)dlsym(handle, "IOHIDEventSystemClientCreate");
    VitalsSetMatchingFn set_matching =
        (VitalsSetMatchingFn)dlsym(handle, "IOHIDEventSystemClientSetMatching");
    VitalsCopyServicesFn copy_services =
        (VitalsCopyServicesFn)dlsym(handle, "IOHIDEventSystemClientCopyServices");
    VitalsCopyPropertyFn copy_property =
        (VitalsCopyPropertyFn)dlsym(handle, "IOHIDServiceClientCopyProperty");
    g_copy_event =
        (VitalsCopyEventFn)dlsym(handle, "IOHIDServiceClientCopyEvent");
    g_get_float =
        (VitalsGetFloatFn)dlsym(handle, "IOHIDEventGetFloatValue");

    if (create_client == NULL || set_matching == NULL || copy_services == NULL ||
        copy_property == NULL || g_copy_event == NULL || g_get_float == NULL) {
        return;
    }

    g_hid_client = create_client(kCFAllocatorDefault);
    if (g_hid_client == NULL) {
        return;
    }

    /* Apple Silicon thermal sensors live on usage page 0xFF00, usage 5. */
    int page = 0xFF00;
    int usage = 5;
    CFNumberRef page_number = CFNumberCreate(kCFAllocatorDefault, kCFNumberIntType, &page);
    CFNumberRef usage_number = CFNumberCreate(kCFAllocatorDefault, kCFNumberIntType, &usage);
    if (page_number == NULL || usage_number == NULL) {
        if (page_number != NULL) CFRelease(page_number);
        if (usage_number != NULL) CFRelease(usage_number);
        return;
    }

    const void *matching_keys[2] = { CFSTR("PrimaryUsagePage"), CFSTR("PrimaryUsage") };
    const void *matching_values[2] = { page_number, usage_number };
    CFDictionaryRef matching = CFDictionaryCreate(
        kCFAllocatorDefault,
        matching_keys,
        matching_values,
        2,
        &kCFTypeDictionaryKeyCallBacks,
        &kCFTypeDictionaryValueCallBacks
    );
    CFRelease(page_number);
    CFRelease(usage_number);
    if (matching == NULL) {
        return;
    }

    set_matching(g_hid_client, matching);
    CFRelease(matching);

    g_hid_services = copy_services(g_hid_client);
    if (g_hid_services == NULL) {
        return;
    }

    CFIndex count = CFArrayGetCount(g_hid_services);
    for (CFIndex i = 0; i < count && g_temp_count < VITALS_MAX_SENSORS; i++) {
        VitalsHIDService service = CFArrayGetValueAtIndex(g_hid_services, i);
        if (service == NULL) {
            continue;
        }

        CFTypeRef property = copy_property(service, CFSTR("Product"));
        if (property == NULL) {
            continue;
        }

        char name[64] = {0};
        if (CFGetTypeID(property) == CFStringGetTypeID()) {
            CFStringGetCString((CFStringRef)property, name, sizeof(name),
                               kCFStringEncodingUTF8);
        }
        CFRelease(property);

        if (name[0] == '\0' || !looks_like_temperature_sensor(name)) {
            continue;
        }

        g_temp_services[g_temp_count] = service;
        strncpy(g_temp_names[g_temp_count], name, sizeof(g_temp_names[0]) - 1);
        g_temp_names[g_temp_count][sizeof(g_temp_names[0]) - 1] = '\0';
        g_temp_count++;
    }
}

int vitals_temp_count(void) {
    load_temperature_sensors();
    return g_temp_count;
}

const char *vitals_temp_name(int index) {
    if (index < 0 || index >= g_temp_count) {
        return "";
    }
    return g_temp_names[index];
}

double vitals_temp_value(int index) {
    if (index < 0 || index >= g_temp_count || g_hid_services == NULL ||
        g_copy_event == NULL || g_get_float == NULL) {
        return NAN;
    }

    VitalsHIDService service = g_temp_services[index];
    if (service == NULL) {
        return NAN;
    }

    VitalsHIDEvent event = g_copy_event(service, VITALS_EVENT_TYPE_TEMPERATURE, 0, 0);
    if (event == NULL) {
        return NAN;
    }

    double value = g_get_float(event, VITALS_TEMPERATURE_FIELD);
    CFRelease(event);
    return value;
}

/* ------------------------------------------------------------------ */
/* AppleSMC (fans, legacy temperatures)                               */
/* ------------------------------------------------------------------ */

#define VITALS_SMC_KERNEL_INDEX 2
#define VITALS_SMC_READ_BYTES 5
#define VITALS_SMC_READ_INDEX 8
#define VITALS_SMC_READ_KEYINFO 9

typedef struct {
    char major;
    char minor;
    char build;
    char reserved;
    unsigned short release;
} VitalsSMCVersion;

typedef struct {
    unsigned short version;
    unsigned short length;
    unsigned int cpuPLimit;
    unsigned int gpuPLimit;
    unsigned int memPLimit;
} VitalsSMCPLimit;

typedef struct {
    unsigned int dataSize;
    unsigned int dataType;
    char dataAttributes;
} VitalsSMCKeyInfo;

typedef struct {
    unsigned int key;
    VitalsSMCVersion vers;
    VitalsSMCPLimit pLimitData;
    VitalsSMCKeyInfo keyInfo;
    char result;
    char status;
    char data8;
    unsigned int data32;
    unsigned char bytes[32];
} VitalsSMCKeyData;

typedef struct {
    char key[5];
    unsigned int dataSize;
    char dataType[5];
    unsigned char bytes[32];
} VitalsSMCValue;

static io_connect_t g_smc_connection = 0;
static int g_smc_opened = 0;

static int smc_open(void) {
    if (g_smc_opened) {
        return g_smc_connection != 0;
    }
    g_smc_opened = 1;

    io_service_t service = IOServiceGetMatchingService(
        kIOMainPortDefault, IOServiceMatching("AppleSMC"));
    if (service == 0) {
        return 0;
    }

    kern_return_t result = IOServiceOpen(service, mach_task_self(), 0, &g_smc_connection);
    IOObjectRelease(service);
    if (result != KERN_SUCCESS) {
        g_smc_connection = 0;
        return 0;
    }
    return 1;
}

static unsigned int smc_key_from_string(const char *key) {
    return ((unsigned int)(unsigned char)key[0] << 24) |
           ((unsigned int)(unsigned char)key[1] << 16) |
           ((unsigned int)(unsigned char)key[2] << 8) |
           ((unsigned int)(unsigned char)key[3]);
}

static int smc_read(const char *key, VitalsSMCValue *value) {
    if (!smc_open()) {
        return 0;
    }

    VitalsSMCKeyData input;
    VitalsSMCKeyData output;
    size_t output_size = sizeof(output);

    memset(&input, 0, sizeof(input));
    memset(&output, 0, sizeof(output));
    input.key = smc_key_from_string(key);
    input.data8 = VITALS_SMC_READ_KEYINFO;

    kern_return_t result = IOConnectCallStructMethod(
        g_smc_connection, VITALS_SMC_KERNEL_INDEX,
        &input, sizeof(input), &output, &output_size);
    if (result != KERN_SUCCESS) {
        return 0;
    }

    unsigned int data_size = output.keyInfo.dataSize;
    unsigned int data_type = output.keyInfo.dataType;
    if (data_size == 0 || data_size > 32) {
        return 0;
    }

    memset(&input, 0, sizeof(input));
    memset(&output, 0, sizeof(output));
    input.key = smc_key_from_string(key);
    input.keyInfo.dataSize = data_size;
    input.data8 = VITALS_SMC_READ_BYTES;
    output_size = sizeof(output);

    result = IOConnectCallStructMethod(
        g_smc_connection, VITALS_SMC_KERNEL_INDEX,
        &input, sizeof(input), &output, &output_size);
    if (result != KERN_SUCCESS) {
        return 0;
    }

    memset(value, 0, sizeof(*value));
    memcpy(value->key, key, 4);
    value->key[4] = '\0';
    value->dataSize = data_size;
    value->dataType[0] = (char)((data_type >> 24) & 0xff);
    value->dataType[1] = (char)((data_type >> 16) & 0xff);
    value->dataType[2] = (char)((data_type >> 8) & 0xff);
    value->dataType[3] = (char)(data_type & 0xff);
    value->dataType[4] = '\0';
    memcpy(value->bytes, output.bytes, sizeof(value->bytes));
    return 1;
}

static double smc_decode(const VitalsSMCValue *value) {
    const unsigned char *bytes = value->bytes;

    if (strncmp(value->dataType, "sp78", 4) == 0) {
        int16_t raw = (int16_t)(((uint16_t)bytes[0] << 8) | (uint16_t)bytes[1]);
        return (double)raw / 256.0;
    }
    if (strncmp(value->dataType, "fpe2", 4) == 0) {
        uint16_t raw = (uint16_t)(((uint16_t)bytes[0] << 8) | (uint16_t)bytes[1]);
        return (double)raw / 4.0;
    }
    if (strncmp(value->dataType, "flt ", 4) == 0) {
        /* AppleSMC floats are native little-endian on Apple Silicon. */
        float result;
        memcpy(&result, bytes, sizeof(result));
        return (double)result;
    }
    if (strncmp(value->dataType, "ui8 ", 4) == 0) {
        return (double)bytes[0];
    }
    if (strncmp(value->dataType, "ui16", 4) == 0) {
        return (double)(((uint16_t)bytes[0] << 8) | (uint16_t)bytes[1]);
    }
    if (strncmp(value->dataType, "ui32", 4) == 0) {
        uint32_t raw = ((uint32_t)bytes[0] << 24) | ((uint32_t)bytes[1] << 16) |
                       ((uint32_t)bytes[2] << 8) | (uint32_t)bytes[3];
        return (double)raw;
    }
    return NAN;
}

int vitals_fan_count(void) {
    VitalsSMCValue value;
    if (smc_read("FNum", &value)) {
        double count = smc_decode(&value);
        if (isfinite(count) && count >= 0) {
            int fans = (int)count;
            return fans > 8 ? 8 : fans;
        }
    }

    int fans = 0;
    for (int i = 0; i < 8; i++) {
        char key[5];
        snprintf(key, sizeof(key), "F%dAc", i);
        if (smc_read(key, &value)) {
            fans = i + 1;
        }
    }
    return fans;
}

double vitals_fan_rpm(int index) {
    if (index < 0 || index > 7) {
        return NAN;
    }
    char key[5];
    snprintf(key, sizeof(key), "F%dAc", index);
    VitalsSMCValue value;
    if (!smc_read(key, &value)) {
        return NAN;
    }
    double rpm = smc_decode(&value);
    if (!isfinite(rpm) || rpm < 0 || rpm > 20000) {
        return NAN;
    }
    return rpm;
}

/* ------------------------------------------------------------------ */
/* Apple Silicon temperature sensors via SMC                          */
/*                                                                     */
/* On M-series chips the AppleSMC temperature keys are the real die
   readings (Tp and Te keys for CPU clusters, Tg keys for GPU, TCM keys
   for the SoC hotspot). Key names vary by generation, so enumerate once
   and cache the matching keys instead of relying on a fixed list. */
/* ------------------------------------------------------------------ */

#define VITALS_SMC_MAX_TEMP_KEYS 96

static char g_smc_cpu_keys[VITALS_SMC_MAX_TEMP_KEYS][5];
static int g_smc_cpu_key_count = -1;
static char g_smc_gpu_keys[VITALS_SMC_MAX_TEMP_KEYS][5];
static int g_smc_gpu_key_count = -1;
static char g_smc_soc_keys[8][5];
static int g_smc_soc_key_count = -1;

static int smc_key_is_cpu_temp(const char *key) {
    return strncmp(key, "Tp", 2) == 0 || strncmp(key, "Te", 2) == 0;
}

static int smc_key_is_gpu_temp(const char *key) {
    /* Tg* is the older GPU layout. On the M1 base chip the GPU groups live
       under the a/b/x/z variants of Th1 and Ts1 instead (iSMC: GPU Group
       1/2). Exact suffixes avoid unrelated keys such as Ts1P. */
    if (strncmp(key, "Tg", 2) == 0) {
        return 1;
    }
    if (strlen(key) != 4) {
        return 0;
    }
    if (strncmp(key, "Th1", 3) != 0 && strncmp(key, "Ts1", 3) != 0) {
        return 0;
    }
    char suffix = key[3];
    return suffix == 'a' || suffix == 'b' || suffix == 'x' || suffix == 'z';
}

static int smc_key_is_soc_temp(const char *key) {
    return strcmp(key, "TCMz") == 0 || strcmp(key, "TCMb") == 0;
}

static int smc_enumerate_temperature_keys(
    char keys[][5],
    int max_keys,
    int (*accept)(const char *key)
) {
    VitalsSMCValue count_value;
    if (!smc_read("#KEY", &count_value) || !smc_open()) {
        return 0;
    }

    double decoded = smc_decode(&count_value);
    if (!isfinite(decoded) || decoded <= 0 || decoded > 10000) {
        return 0;
    }
    unsigned int total = (unsigned int)decoded;
    int found = 0;

    for (unsigned int index = 0; index < total && found < max_keys; index++) {
        VitalsSMCKeyData input;
        VitalsSMCKeyData output;
        size_t output_size = sizeof(output);

        memset(&input, 0, sizeof(input));
        memset(&output, 0, sizeof(output));
        input.data8 = VITALS_SMC_READ_INDEX;
        input.data32 = index;

        kern_return_t result = IOConnectCallStructMethod(
            g_smc_connection, VITALS_SMC_KERNEL_INDEX,
            &input, sizeof(input), &output, &output_size);
        if (result != KERN_SUCCESS) {
            continue;
        }

        char key[5] = {
            (char)((output.key >> 24) & 0xff),
            (char)((output.key >> 16) & 0xff),
            (char)((output.key >> 8) & 0xff),
            (char)(output.key & 0xff),
            '\0'
        };
        if (accept(key)) {
            memcpy(keys[found], key, 5);
            found++;
        }
    }
    return found;
}

/* Some MacBookPro17,1 boards expose an alternate M1 sensor layout:
   Tp2a/Tp3a/.../Te0a/Te3a are the real per-cluster die sensors, while the
   b, x and z variants next to them are auxiliary probes that read noticeably
   hotter. The same pattern applies to the M1 GPU groups (Th1 and Ts1). Prefer
   the "a" reading whenever its siblings exist. */
static int smc_key_is_auxiliary_sensor(char keys[][5], int count, const char *key) {
    if (strlen(key) != 4) {
        return 0;
    }
    char suffix = key[3];
    if (suffix != 'b' && suffix != 'x' && suffix != 'z') {
        return 0;
    }

    char primary[5] = { key[0], key[1], key[2], 'a', '\0' };
    for (int i = 0; i < count; i++) {
        if (strcmp(keys[i], primary) == 0) {
            return 1;
        }
    }
    return 0;
}

static double smc_max_temperature(char keys[][5], int count, int skip_auxiliary) {
    double best = NAN;
    for (int i = 0; i < count; i++) {
        if (skip_auxiliary && smc_key_is_auxiliary_sensor(keys, count, keys[i])) {
            continue;
        }

        VitalsSMCValue value;
        if (!smc_read(keys[i], &value)) {
            continue;
        }
        if (strncmp(value.dataType, "flt ", 4) != 0) {
            continue;
        }
        double temperature = smc_decode(&value);
        if (!isfinite(temperature) || temperature < 15.0 || temperature > 130.0) {
            continue;
        }
        /* 40.0 is used as a placeholder by some inactive sensors. */
        if (fabs(temperature - 40.0) < 0.001) {
            continue;
        }
        if (isnan(best) || temperature > best) {
            best = temperature;
        }
    }
    return best;
}

double vitals_smc_cpu_temp(void) {
    if (g_smc_cpu_key_count < 0) {
        g_smc_cpu_key_count = smc_enumerate_temperature_keys(
            g_smc_cpu_keys, VITALS_SMC_MAX_TEMP_KEYS, smc_key_is_cpu_temp);
    }
    double temperature = smc_max_temperature(g_smc_cpu_keys, g_smc_cpu_key_count, 1);
    if (isfinite(temperature)) {
        return temperature;
    }

    /* Classic Intel keys, used only when no Apple Silicon keys exist. */
    static const char *keys[] = {
        "Tp09", "Tp0T", "Tp0P", "Tp0D", "Te05", "TC0P", "TC0D"
    };
    for (size_t i = 0; i < sizeof(keys) / sizeof(keys[0]); i++) {
        VitalsSMCValue value;
        if (!smc_read(keys[i], &value)) {
            continue;
        }
        double fallback = smc_decode(&value);
        if (isfinite(fallback) && fallback > 5.0 && fallback < 150.0) {
            return fallback;
        }
    }
    return NAN;
}

double vitals_smc_gpu_temp(void) {
    if (g_smc_gpu_key_count < 0) {
        g_smc_gpu_key_count = smc_enumerate_temperature_keys(
            g_smc_gpu_keys, VITALS_SMC_MAX_TEMP_KEYS, smc_key_is_gpu_temp);
    }
    return smc_max_temperature(g_smc_gpu_keys, g_smc_gpu_key_count, 1);
}

double vitals_smc_soc_temp(void) {
    if (g_smc_soc_key_count < 0) {
        g_smc_soc_key_count = smc_enumerate_temperature_keys(
            g_smc_soc_keys, 8, smc_key_is_soc_temp);
    }
    return smc_max_temperature(g_smc_soc_keys, g_smc_soc_key_count, 0);
}
