
-- variable BIND para la fecha de proceso
VARIABLE b_fecha_proceso VARCHAR2(10);
EXEC :b_fecha_proceso := '18/01/2026'; 

SET SERVEROUTPUT ON;

DECLARE
    -- %TYPE en al menos 3 variables para integridad de datos
    v_sueldo_base    empleado.sueldo_base%TYPE;
    v_id_est_civil   empleado.id_estado_civil%TYPE;
    v_dv_run         empleado.dvrun_emp%TYPE;
    
    -- Variables para el procesamiento de datos
    v_id_emp         empleado.id_emp%TYPE;
    v_nom_emp        empleado.pnombre_emp%TYPE;
    v_ape_emp        empleado.appaterno_emp%TYPE;
    v_numrun         empleado.numrun_emp%TYPE;
    v_fec_contrato   empleado.fecha_contrato%TYPE;
    v_fec_nac        empleado.fecha_nac%TYPE;
    
    -- Variables para lógica del negocio
    v_est_civil_letra CHAR(1);
    v_nom_usuario    VARCHAR2(30);
    v_clave_usuario  VARCHAR2(30);
    v_antiguedad     NUMBER;
    v_contador       NUMBER := 0;

BEGIN
    --  Limpieza de la tabla destino para asegurar un proceso limpio
    EXECUTE IMMEDIATE 'TRUNCATE TABLE USUARIO_CLAVE';

    --  Bucle FOR para recorrer la nómina de empleados de forma secuencial
    FOR r IN (SELECT * FROM empleado ORDER BY id_emp) LOOP
        
        -- Asignación de valores del registro actual a variables locales
        v_id_emp       := r.id_emp;
        v_numrun       := r.numrun_emp;
        v_dv_run       := r.dvrun_emp;
        v_nom_emp      := r.pnombre_emp;
        v_ape_emp      := r.appaterno_emp;
        v_sueldo_base  := r.sueldo_base;
        v_id_est_civil := r.id_estado_civil;
        v_fec_contrato := r.fecha_contrato;
        v_fec_nac      := r.fecha_nac;

        -- Obtención de inicial del estado civil 
        SELECT LOWER(SUBSTR(nombre_estado_civil, 1, 1))
          INTO v_est_civil_letra
          FROM estado_civil
         WHERE id_estado_civil = v_id_est_civil;

        -- Cálculo de antigüedad basado en la fecha paramétrica (Variable Bind)
        v_antiguedad := TRUNC(MONTHS_BETWEEN(TO_DATE(:b_fecha_proceso, 'DD/MM/YYYY'), v_fec_contrato) / 12);

        -- Generacion nombre de usuario 
        v_nom_usuario := v_est_civil_letra || 
                         SUBSTR(v_nom_emp, 1, 3) || 
                         LENGTH(v_nom_emp) || 
                         '*' || 
                         SUBSTR(v_sueldo_base, -1) || 
                         v_dv_run || 
                         v_antiguedad;

        -- Condicional para aplicar sufijo 'X' por baja antigüedad
        IF v_antiguedad < 10 THEN
            v_nom_usuario := v_nom_usuario || 'X';
        END IF;

        -- Generacion de clave
        -- Lógica de transformación del apellido según Estado Civil
        IF v_id_est_civil IN (10, 60) THEN 
            v_ape_emp := LOWER(SUBSTR(v_ape_emp, 1, 2));
        ELSIF v_id_est_civil IN (20, 30) THEN 
            v_ape_emp := LOWER(SUBSTR(v_ape_emp, 1, 1) || SUBSTR(v_ape_emp, -1));
        ELSIF v_id_est_civil = 40 THEN 
            v_ape_emp := LOWER(SUBSTR(v_ape_emp, -3, 2));
        ELSE 
            v_ape_emp := LOWER(SUBSTR(v_ape_emp, -2));
        END IF;

        -- Construcción de clave combinando RUN, Año, Sueldo, Apellido e ID
        v_clave_usuario := SUBSTR(v_numrun, 3, 1) || 
                           (EXTRACT(YEAR FROM v_fec_nac) + 2) || 
                           (SUBSTR(v_sueldo_base, -3) - 1) || 
                           v_ape_emp || 
                           v_id_emp || 
                           TO_CHAR(TO_DATE(:b_fecha_proceso, 'DD/MM/YYYY'), 'MMYYYY');

        -- Inserción de resultados en la tabla de seguridad
        INSERT INTO usuario_clave (id_emp, numrun_emp, dvrun_emp, nombre_empleado, nombre_usuario, clave_usuario)
        VALUES (v_id_emp, v_numrun, v_dv_run, v_nom_emp || ' ' || r.appaterno_emp, v_nom_usuario, v_clave_usuario);

        v_contador := v_contador + 1;
    END LOOP;

    -- Confirmación 
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('PROCESO EXITOSO. Empleados procesados: ' || v_contador);

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        DBMS_OUTPUT.PUT_LINE('ERROR EN EL PROCESO: ' || SQLERRM);
END;
/

-- Consulta para verificar la carga de datos 
SELECT 
    id_emp AS "ID EMP",
    numrun_emp || '-' || dvrun_emp AS "RUN",
    nombre_empleado AS "NOMBRE COMPLETO",
    nombre_usuario AS "USUARIO",
    clave_usuario AS "CLAVE SEGURIDAD"
FROM usuario_clave
ORDER BY id_emp;