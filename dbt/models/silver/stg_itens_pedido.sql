{#
    Itens da raw_order_details, com o preço e o desconto convertidos de real para decimal(10,2), porque o
    ponto flutuante guarda uma aproximação do valor: o desconto de 0,15 fica 0,15000000596046448.
    Os valores são mantidos como praticados na venda: o preço diferente do preço atual do produto é
    histórico de preço, e os descontos fora das faixas de 5% foram os concedidos. Os dois casos estão
    nas auditorias audit_precos_divergentes e audit_descontos_fora_do_padrao.
#}

select
    cast(order_id as integer)         as cd_pedido,
    cast(product_id as integer)       as cd_produto,
    cast(unit_price as decimal(10,2)) as vl_preco_unitario,
    cast(quantity as integer)         as qt_vendida,
    cast(discount as decimal(10,2))   as pc_desconto,
    {{audit_columns('silver')}}
from
    {{source('bronze', 'raw_order_details')}}