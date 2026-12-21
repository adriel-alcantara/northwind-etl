{#
    Chave substituta (sk_) a partir das colunas da chave natural, de dentro para fora:
    1. dbt_utils.generate_surrogate_key: calcula o hash md5 das colunas;
    2. cast: fixa o tipo em varchar(32), o tamanho do hash md5.
    A dimensão e a fato usam esta macro, para que a chave seja calculada da mesma forma nas duas.
#}
{% macro generate_sk(colunas) -%}
    cast({{dbt_utils.generate_surrogate_key(colunas)}} as varchar(32))
{%- endmacro %}
