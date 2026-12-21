{#
    Padroniza um campo de texto, de dentro para fora:
    1. regexp_replace: troca qualquer sequência de espaços, tabulações ou quebras de linha por um espaço;
    2. trim: remove os espaços do início e do fim;
    3. unaccent: remove os acentos;
    4. upper: converte para maiúsculas;
    5. nullif: transforma texto vazio em nulo.
#}

{% macro normalize_text(coluna) -%}
    nullif(upper(unaccent(trim(regexp_replace({{ coluna }}, '\s+', ' ', 'g')))), '')
{%- endmacro %}