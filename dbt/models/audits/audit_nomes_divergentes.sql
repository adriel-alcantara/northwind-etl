select
    pedidos.cd_pedido       as cd_pedido,
    pedidos.dt_pedido       as dt_pedido,
    pedidos.cd_cliente      as cd_cliente,
    clientes.nm_empresa     as nm_empresa_cadastro,
    pedidos.nm_destinatario as nm_destinatario_pedido
from
    {{ref('stg_pedidos')}} as pedidos

inner join {{ref('stg_clientes')}} as clientes on clientes.cd_cliente = pedidos.cd_cliente

where
    pedidos.nm_destinatario <> clientes.nm_empresa

order by
    pedidos.dt_pedido,
    pedidos.cd_pedido
