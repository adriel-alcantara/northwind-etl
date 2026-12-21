{#
    Pedidos da raw_orders, com os tratamentos:
    - frete convertido de real para decimal(10,2), porque o ponto flutuante guarda uma aproximação
      do valor, e as somas acumulam a diferença;
    - textos padronizados pela macro normalize_text e país de entrega por extenso pelo seeds_de_para_paises,
      com as mesmas regras da stg_clientes;
    - data de envio nula mantida, porque indica pedido ainda não enviado;
    - indicador fl_enviado, calculado a partir da data de envio, para separar os pedidos enviados
      dos ainda não enviados sem depender do nulo.
    O nome do destinatário que difere do cadastro de clientes é mantido e listado na audit_nomes_divergentes.
#}

with cte_pedidos as (
    select
        cast(order_id as integer)                                   as cd_pedido,
        cast({{normalize_text('customer_id')}} as varchar(5))       as cd_cliente,
        cast(employee_id as integer)                                as cd_funcionario,
        cast(order_date as date)                                    as dt_pedido,
        cast(required_date as date)                                 as dt_entrega_prevista,
        cast(shipped_date as date)                                  as dt_envio,
        cast(shipped_date is not null as boolean)                   as fl_enviado,
        cast(ship_via as integer)                                   as cd_transportadora,
        cast(freight as decimal(10,2))                              as vl_frete,
        cast({{normalize_text('ship_name')}} as varchar(40))        as nm_destinatario,
        cast({{normalize_text('ship_address')}} as varchar(60))     as ds_endereco_entrega,
        cast({{normalize_text('ship_city')}} as varchar(15))        as nm_cidade_entrega,
        cast({{normalize_text('ship_region')}} as varchar(15))      as nm_regiao_entrega,
        cast({{normalize_text('ship_postal_code')}} as varchar(10)) as cd_postal_entrega,
        {{normalize_text('ship_country')}}                          as nm_pais_origem
    from
        {{source('bronze', 'raw_orders')}}
),

cte_de_para_paises as (
    select
        *
    from
        {{ref('seeds_de_para_paises')}}
)

select
    pedidos.cd_pedido,
    pedidos.cd_cliente,
    pedidos.cd_funcionario,
    pedidos.dt_pedido,
    pedidos.dt_entrega_prevista,
    pedidos.dt_envio,
    pedidos.fl_enviado,
    pedidos.cd_transportadora,
    pedidos.vl_frete,
    pedidos.nm_destinatario,
    pedidos.ds_endereco_entrega,
    pedidos.nm_cidade_entrega,
    pedidos.nm_regiao_entrega,
    pedidos.cd_postal_entrega,
    cast(coalesce(paises.nm_pais, pedidos.nm_pais_origem) as varchar(15)) as nm_pais_entrega,
    {{audit_columns('silver')}}
from
    cte_pedidos as pedidos

left join cte_de_para_paises as paises on paises.nm_pais_origem = pedidos.nm_pais_origem