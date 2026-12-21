{#
    Falha nos registros em que o texto da coluna é diferente do resultado da macro normalize_text,
    ou seja, com espaço no início ou no fim, espaços repetidos, acento, letra minúscula ou texto vazio.
#}
{% test normalized_text(model, column_name) %}

    select
        *
    from
        {{model}}

    where
        -- is distinct from, e não <>, por causa do nulo: a macro transforma texto vazio em nulo, e '' <> nulo
        -- dá nulo, o que descartaria a linha e deixaria o texto vazio passar. Com o is distinct from, texto
        -- vazio contra nulo é diferente (o teste falha), e nulo contra nulo é igual (o teste passa).
        {{column_name}} is distinct from {{normalize_text(column_name)}}

{% endtest %}
