with cte_datas as (
    select
        cast(dia as date) as dt_base
    from
        generate_series(
            (select min(dt_pedido) from {{ref('stg_pedidos')}}),
            (select max(dt_entrega_prevista) from {{ref('stg_pedidos')}}),
            interval '1 day'
        ) as dia
),

cte_base_calculo as (
    select
        dt_base,
        cast(extract(year from dt_base) as integer)    as nr_ano,
        cast(extract(quarter from dt_base) as integer) as nr_trimestre,
        cast(extract(month from dt_base) as integer)   as nr_mes,
        cast(extract(day from dt_base) as integer)     as nr_dia,
        cast(extract(dow from dt_base) as integer) + 1 as nr_dia_semana
    from
        cte_datas
),

cte_base_formatada as (
    select
        dt_base,
        nr_ano,
        nr_trimestre,
        nr_mes,
        nr_dia,
        nr_dia_semana,
        (array['Janeiro', 'Fevereiro', 'Março', 'Abril', 'Maio', 'Junho', 'Julho', 'Agosto', 'Setembro', 'Outubro', 'Novembro', 'Dezembro'])[nr_mes] as ds_mes,
        (array['Jan', 'Fev', 'Mar', 'Abr', 'Mai', 'Jun', 'Jul', 'Ago', 'Set', 'Out', 'Nov', 'Dez'])[nr_mes]                                          as sg_mes,
        (array['Domingo', 'Segunda', 'Terça', 'Quarta', 'Quinta', 'Sexta', 'Sábado'])[nr_dia_semana]                                                 as ds_dia_semana,
        (array['Dom', 'Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb'])[nr_dia_semana]                                                                      as sg_dia_semana
    from
        cte_base_calculo
)

select
    dt_base                                                                                          as sk_data,
    nr_ano                                                                                           as nr_ano,
    nr_trimestre                                                                                     as nr_trimestre,
    nr_mes                                                                                           as nr_mes,
    nr_dia                                                                                           as nr_dia,
    nr_dia_semana                                                                                    as nr_dia_semana,
    nr_ano * 100 + nr_mes                                                                            as nr_ano_mes,
    nr_ano * 10000 + nr_mes * 100 + nr_dia                                                           as nr_ano_mes_dia,
    cast(ds_mes as varchar(9))                                                                       as ds_mes,
    cast(sg_mes as varchar(3))                                                                       as sg_mes,
    cast(sg_mes || '/' || nr_ano as varchar(8))                                                      as ds_mes_ano,
    cast(ds_dia_semana as varchar(7))                                                                as ds_dia_semana,
    cast(sg_dia_semana as varchar(3))                                                                as sg_dia_semana,
    cast(to_char(dt_base, 'DD') || '/' || sg_mes as varchar(6))                                      as ds_dia_mes,
    cast(to_char(dt_base, 'DD/MM/YYYY') || ' (' || sg_dia_semana || ')' as varchar(16))              as ds_data_dia_semana,
    nr_dia_semana in (1, 7)                                                                          as fl_fim_de_semana,
    cast(case when nr_dia_semana in (1, 7) then 'Fim de Semana' else 'Dia Útil' end as varchar(13)) as ds_dia_util,
    {{audit_columns('gold')}}
from
    cte_base_formatada