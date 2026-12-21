select
    cast(order_id as integer)         as cd_pedido,
    cast(product_id as integer)       as cd_produto,
    cast(unit_price as decimal(10,2)) as vl_preco_unitario,
    cast(quantity as integer)         as qt_vendida,
    cast(discount as decimal(10,2))   as pc_desconto,
    {{audit_columns('silver')}}
from
    {{source('bronze', 'raw_order_details')}}