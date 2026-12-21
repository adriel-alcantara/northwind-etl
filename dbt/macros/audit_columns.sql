{#
    Colunas de auditoria, incluídas no fim do select final de cada modelo:
    - dh_carga_<camada>: data e hora em que o dbt gravou o registro na camada;
    - cd_execucao_dbt: identificador da execução do dbt (invocation_id), o mesmo em todos os modelos de uma execução.
#}
{% macro audit_columns(camada) -%}
    cast(current_timestamp as timestamptz) as dh_carga_{{camada}},
    cast('{{ invocation_id }}' as uuid)    as cd_execucao_dbt
{%- endmacro %}