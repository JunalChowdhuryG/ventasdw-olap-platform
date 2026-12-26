package pe.ventasdw.etl;

import io.micrometer.core.instrument.Gauge;
import io.micrometer.core.instrument.MeterRegistry;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.concurrent.atomic.AtomicLong;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Component;
import pe.ventasdw.etl.core.EtlResultado;

/**
 * Publica las metricas del ETL para Prometheus , Los nombres se ven asi en /actuator/prometheus:
 * etl_ejecuciones_total, etl_filas_extraidas_total, etl_filas_cargadas_total, etl_filas_excluidas_total,
 * etl_excepciones_total{regla,severidad}, etl_duracion_seconds{fase} y etl_ultima_ejecucion_exitosa_timestamp
 */
@Component
public class EtlMetricas {

    private static final Logger LOG = LoggerFactory.getLogger(EtlMetricas.class);

    private static final List<String> TIPOS_DE_CARGA = List.of("INICIAL", "INCREMENTAL", "TOTAL");
    private static final List<String> FASES = List.of("reinicio", "extraccion", "dimensiones", "calidad", "hechos", "control", "agregados");
     
    private static final Map<String, String> REGLAS = Map.ofEntries(
            Map.entry("LINEA_DUPLICADA", "ADVERTENCIA"), Map.entry("CLAVE_NULA", "ERROR"), Map.entry("FECHA_FUTURA", "ERROR"),
            Map.entry("FECHA_FUERA_DE_RANGO", "ERROR"), Map.entry("CANTIDAD_NO_POSITIVA", "ERROR"),
            Map.entry("PRECIO_NO_IMPUTABLE", "ERROR"), Map.entry("PRECIO_NULO", "CORREGIDO"),
            Map.entry("PRECIO_ATIPICO", "ADVERTENCIA"), Map.entry("ESTADO_DESCONOCIDO", "ADVERTENCIA"),
            Map.entry("PRODUCTO_NULO", "CORREGIDO"), Map.entry("PRODUCTO_INEXISTENTE", "CORREGIDO"),
            Map.entry("CLIENTE_NULO", "CORREGIDO"), Map.entry("CLIENTE_INEXISTENTE", "CORREGIDO"),
            Map.entry("EMPLEADO_INEXISTENTE", "CORREGIDO"));

    private final MeterRegistry registro;
    private final AtomicLong ultimaExitosa = new AtomicLong(0);

    public EtlMetricas(MeterRegistry registro, JdbcTemplate dwh) {
        this.registro = registro;
        
        try {
            Double epoch = dwh.queryForObject(
                    "SELECT extract(epoch FROM max(fin)) FROM etl.ejecucion WHERE estado = 'EXITOSA'", Double.class);
            if (epoch != null) {
                ultimaExitosa.set(epoch.longValue());
            }
        } catch (RuntimeException e) {
            LOG.warn("No se pudo leer la ultima ejecucion exitosa del ETL: {}", e.getMessage());
        }
        registrarEnCero();
        Gauge.builder("etl.ultima.ejecucion.exitosa.timestamp", ultimaExitosa, AtomicLong::get)
                .description("Instante (segundos desde 1970) de la ultima ejecucion exitosa del ETL")
                .register(registro);
    }

    /**
     * Micrometer crea cada contador cuando ocurre el primer evento
     */
    private void registrarEnCero() {
        TIPOS_DE_CARGA.forEach(t -> registro.counter("etl.ejecuciones", "estado", "EXITOSA", "tipo", t));
        registro.counter("etl.ejecuciones", "estado", "FALLIDA", "tipo", "DESCONOCIDO");
        registro.counter("etl.filas.extraidas");
        registro.counter("etl.filas.cargadas");
        registro.counter("etl.filas.excluidas");
        REGLAS.forEach((regla, severidad) -> registro.counter("etl.excepciones", "regla", regla, "severidad", severidad));
        FASES.forEach(fase -> registro.timer("etl.duracion", "fase", fase));
    }

    public void registrar(EtlResultado r) {
        registro.counter("etl.ejecuciones", "estado", r.estado(), "tipo", r.tipoCarga()).increment();
        registro.counter("etl.filas.extraidas").increment(r.filasExtraidas());
        registro.counter("etl.filas.cargadas").increment(r.filasCargadas());
        registro.counter("etl.filas.excluidas").increment(r.filasExcluidas());
        r.excepcionesPorRegla().forEach((claveRegla, n) -> {
            // La clave llega como "REGLA (SEVERIDAD)"
            int i = claveRegla.indexOf(" (");
            String regla = i > 0 ? claveRegla.substring(0, i) : claveRegla;
            String severidad = i > 0 ? claveRegla.substring(i + 2, claveRegla.length() - 1) : "";
            registro.counter("etl.excepciones", "regla", regla, "severidad", severidad).increment(n);
        });
        r.duracionesMs().forEach((fase, ms) -> registro.timer("etl.duracion", "fase", fase).record(Duration.ofMillis(ms)));
        ultimaExitosa.set(Instant.now().getEpochSecond());
    }

    public void registrarFallo() {
        registro.counter("etl.ejecuciones", "estado", "FALLIDA", "tipo", "DESCONOCIDO").increment();
    }
}
