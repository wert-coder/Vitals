#ifndef VITALS_SENSORS_H
#define VITALS_SENSORS_H

#ifdef __cplusplus
extern "C" {
#endif

/* Temperature sensors discovered through IOHID (Apple Silicon). */
int vitals_temp_count(void);
const char *vitals_temp_name(int index);
double vitals_temp_value(int index);

/* Fan speeds read through the AppleSMC user client. */
int vitals_fan_count(void);
double vitals_fan_rpm(int index);

/* Last-resort CPU temperature from classic SMC keys (mostly Intel). */
double vitals_smc_cpu_temp(void);

#ifdef __cplusplus
}
#endif

#endif /* VITALS_SENSORS_H */
