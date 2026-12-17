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

/* Apple Silicon CPU / GPU / SoC die temperatures via SMC key discovery.
   Returns NAN when no matching sensors are available. */
double vitals_smc_cpu_temp(void);
double vitals_smc_gpu_temp(void);
double vitals_smc_soc_temp(void);

#ifdef __cplusplus
}
#endif

#endif /* VITALS_SENSORS_H */
