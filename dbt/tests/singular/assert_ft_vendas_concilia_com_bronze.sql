{#
    Concilia a ft_vendas com a Bronze: a quantidade de itens, a quantidade vendida,
    o valor bruto e o frete precisam ser iguais nas duas pontas.
    Os valores da Bronze são convertidos para decimal(10,2), como na Silver, então as
    somas são exatas e uma diferença de um centavo já faz o teste falhar.
    Retorna uma linha, com os totais das duas pontas, quando algum deles não bate.
#}

with cte_bronze_itens as (
    select
        count(*)                                          as qt_itens,
        sum(quantity)                                     as qt_vendida,
        sum(cast(unit_price as decimal(10,2)) * quantity) as vl_bruto
    from
        {{source('bronze', 'raw_order_details')}}
),

cte_bronze_pedidos as (
    select
        sum(cast(freight as decimal(10,2))) as vl_frete
    from
        {{source('bronze', 'raw_orders')}}
),

cte_gold as (
    select
        count(*)              as qt_itens,
        sum(qt_vendida)       as qt_vendida,
        sum(vl_bruto)         as vl_bruto,
        sum(vl_frete_rateado) as vl_frete
    from
        {{ref('ft_vendas')}}
)

select
    bronze_itens.qt_itens   as qt_itens_bronze,
    gold.qt_itens           as qt_itens_gold,
    bronze_itens.qt_vendida as qt_vendida_bronze,
    gold.qt_vendida         as qt_vendida_gold,
    bronze_itens.vl_bruto   as vl_bruto_bronze,
    gold.vl_bruto           as vl_bruto_gold,
    bronze_pedidos.vl_frete as vl_frete_bronze,
    gold.vl_frete           as vl_frete_gold
from
    cte_bronze_itens as bronze_itens

cross join cte_bronze_pedidos as bronze_pedidos
cross join cte_gold as gold

where
    bronze_itens.qt_itens <> gold.qt_itens
    or bronze_itens.qt_vendida <> gold.qt_vendida
    or bronze_itens.vl_bruto <> gold.vl_bruto
    or bronze_pedidos.vl_frete <> gold.vl_frete
