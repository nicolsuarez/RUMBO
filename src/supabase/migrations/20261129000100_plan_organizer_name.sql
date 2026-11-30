-- PB-12 / US-02: proyección de lectura del detalle, no un perfil público.
create function public.consultar_nombre_organizador_plan(p_plan_id uuid)
returns text
language plpgsql stable security definer set search_path = '' as $$
declare
  v_usuario uuid := auth.uid();
  v_nombre text;
begin
  if v_usuario is null then
    raise exception 'Se requiere una sesión' using errcode = '42501';
  end if;

  -- Como SECURITY DEFINER, reproducir explícitamente plan_leer_publicados_y_propios.
  -- Sin coincidencia visible se devuelve NULL, exista o no el UUID.
  select u.nombre into v_nombre
    from public.plan as p
    join public.usuario as u on u.id_usuario = p.id_organizador
    where p.id_plan = p_plan_id
      and (p.estado in ('publicado', 'cancelado', 'finalizado') or p.id_organizador = v_usuario);
  return v_nombre;
end;
$$;

revoke all on function public.consultar_nombre_organizador_plan(uuid) from public, anon, authenticated, service_role;
grant execute on function public.consultar_nombre_organizador_plan(uuid) to authenticated;
