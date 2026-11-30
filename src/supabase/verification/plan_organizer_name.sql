-- Solo en Supabase local o de pruebas, con todas las migraciones aplicadas.
-- Ejecutar como postgres en una sesión (psql -v ON_ERROR_STOP=1 -f ...).
-- Las aserciones lanzan una excepción al fallar y los datos nunca se confirman.
begin;

insert into auth.users(id,email,raw_user_meta_data) values
('94000000-0000-4000-8000-000000000001','name-owner@example.test','{"nombre":"Ana Organiza","username":"name_owner","telefono":"3001234567","fecha_nacimiento":"1990-01-01","intereses":["Senderismo"]}'),
('94000000-0000-4000-8000-000000000002','name-member@example.test','{"nombre":"Pablo Participa","username":"name_member","telefono":"3001234567","fecha_nacimiento":"1990-01-01","intereses":["Senderismo"]}');
update public.usuario set rol = 'organizador' where id_usuario = '94000000-0000-4000-8000-000000000001';

insert into public.plan(id_plan,id_organizador,titulo,descripcion,lugar,estado,fecha_inicio,id_tipo_actividad,modalidad,cupos_minimos,cupos_maximos,presupuesto)
select f.id, '94000000-0000-4000-8000-000000000001', 'Prueba', 'Prueba', 'Prueba', f.estado,
       now() + interval '1 day', (select id_tipo_actividad from public.tipo_actividad where nombre = 'Senderismo'),
       f.modalidad, 1, 5, 0
from (values
  ('94100000-0000-4000-8000-000000000001'::uuid,'publicado','publico'),
  ('94100000-0000-4000-8000-000000000002'::uuid,'publicado','privado'),
  ('94100000-0000-4000-8000-000000000003'::uuid,'publicado','publico'),
  ('94100000-0000-4000-8000-000000000004'::uuid,'publicado','publico'),
  ('94100000-0000-4000-8000-000000000005'::uuid,'borrador','publico')
) as f(id,estado,modalidad);
update public.plan set estado = 'cancelado' where id_plan = '94100000-0000-4000-8000-000000000003';
update public.plan set estado = 'finalizado', fecha_inicio = now() - interval '1 day'
  where id_plan = '94100000-0000-4000-8000-000000000004';

set local role authenticated;
select set_config('request.jwt.claim.sub','94000000-0000-4000-8000-000000000001',true);
select set_config('request.jwt.claims','{"sub":"94000000-0000-4000-8000-000000000001","role":"authenticated"}',true);
do $$
begin
  if public.consultar_nombre_organizador_plan('94100000-0000-4000-8000-000000000001') is distinct from 'Ana Organiza'
     or public.consultar_nombre_organizador_plan('94100000-0000-4000-8000-000000000005') is distinct from 'Ana Organiza' then
    raise exception 'FAIL: propietario debe ver su plan y su borrador';
  end if;
end $$;

-- Participante sin inscripción: la visibilidad del detalle no depende del chat.
select set_config('request.jwt.claim.sub','94000000-0000-4000-8000-000000000002',true);
select set_config('request.jwt.claims','{"sub":"94000000-0000-4000-8000-000000000002","role":"authenticated"}',true);
do $$
declare v_id uuid;
begin
  foreach v_id in array array[
    '94100000-0000-4000-8000-000000000001'::uuid,
    '94100000-0000-4000-8000-000000000002'::uuid,
    '94100000-0000-4000-8000-000000000003'::uuid,
    '94100000-0000-4000-8000-000000000004'::uuid
  ] loop
    if public.consultar_nombre_organizador_plan(v_id) is distinct from 'Ana Organiza' then
      raise exception 'FAIL: plan visible % debe devolver solo el nombre', v_id;
    end if;
  end loop;
  if public.consultar_nombre_organizador_plan('94100000-0000-4000-8000-000000000005') is not null
     or public.consultar_nombre_organizador_plan('94100000-0000-4000-8000-000000000099') is not null
     or public.consultar_nombre_organizador_plan('94000000-0000-4000-8000-000000000001') is not null then
    raise exception 'FAIL: borrador ajeno, UUID inexistente y UUID de usuario no devuelven datos';
  end if;
  if exists (select 1 from public.usuario where id_usuario = '94000000-0000-4000-8000-000000000001') then
    raise exception 'FAIL: la RLS no debe exponer el perfil del organizador';
  end if;
end $$;

-- Aun con el rol SQL authenticated, una sesión sin claim sub se rechaza.
select set_config('request.jwt.claim.sub','',true);
select set_config('request.jwt.claims','{}',true);
do $$
begin
  begin
    perform public.consultar_nombre_organizador_plan('94100000-0000-4000-8000-000000000001');
    raise exception 'FAIL: se aceptó una sesión sin UID';
  exception when insufficient_privilege then null;
  end;
end $$;

set local role anon;
do $$
begin
  begin
    perform public.consultar_nombre_organizador_plan('94100000-0000-4000-8000-000000000001');
    raise exception 'FAIL: se concedió ejecución a anon';
  exception when insufficient_privilege then null;
  end;
end $$;
reset role;
select 'OK: privacidad y visibilidad del nombre del organizador' as resultado;
rollback;
