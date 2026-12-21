{% macro generate_schema_name(schema_name, node) -%}
    {%- if schema_name is none -%}
        {{ target.schema }}
    {%- else -%}
        {{ schema_name | trim }}
    {%- endif -%}
{%- endmacro %}