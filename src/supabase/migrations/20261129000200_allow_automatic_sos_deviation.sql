-- US3-06 / PB-32: solo simulación. Se mantiene la firma y el tipo de retorno.
create or replace function public.registrar_alerta_sos(
  p_recorrido_id uuid, p_tipo text, p_confirmado boolean
)
returns public.alerta_sos
language plpgsql security definer set search_path = '' as $$
declare
  v_usuario uuid := auth.uid();
  v_recorrido public.recorrido%rowtype;
  v_alerta public.alerta_sos%rowtype;
begin
  if v_usuario is null then raise exception 'Debes iniciar sesión'; end if;
  if p_tipo is null or p_tipo not in ('manual','desvio') then
    raise exception 'Tipo de alerta inválido';
  end if;
  if p_tipo = 'manual' and p_confirmado is distinct from true then
    raise exception 'Debes confirmar la alerta simulada';
  end if;

  -- Serializa el registro con la finalización y conserva el control de propiedad.
  select * into v_recorrido from public.recorrido
    where id_recorrido = p_recorrido_id and id_usuario = v_usuario for update;
  if not found or v_recorrido.estado not in ('activo','pausado') then
    raise exception 'No tienes un recorrido en curso para esta alerta';
  end if;

  insert into public.alerta_sos(id_recorrido,tipo)
    values (v_recorrido.id_recorrido,p_tipo) returning * into v_alerta;
  return v_alerta;
end;
$$;

comment on function public.registrar_alerta_sos(uuid,text,boolean) is
  'Solo simulación. p_confirmado debe ser true para SOS manual. En desvío Flutter envía true para Necesito ayuda y false al vencer el contador; PostgreSQL no verifica el contador local ni exige confirmación para desvío.';
revoke all on function public.registrar_alerta_sos(uuid,text,boolean) from public, anon, authenticated, service_role;
grant execute on function public.registrar_alerta_sos(uuid,text,boolean) to authenticated;
