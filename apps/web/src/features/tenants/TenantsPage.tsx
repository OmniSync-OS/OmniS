import { ActionIcon, Badge, Button, Group, PasswordInput, TextInput } from '@mantine/core';
import { useForm } from '@mantine/form';
import { IconBan, IconPlus, IconUserPlus } from '@tabler/icons-react';
import { useState } from 'react';
import { useAction, useList } from '../../api/useResource';
import { ConfirmModal } from '../../components/ConfirmModal';
import { DataTable } from '../../components/DataTable';
import { FormModal } from '../../components/FormModal';
import { PageHeader } from '../../components/PageHeader';

interface Tenant {
  id: string;
  name: string;
  slug: string;
  status: 'ACTIVE' | 'SUSPENDED';
  createdAt: string;
}

const BASE = '/api/v1/tenants';

interface UserInput { username: string; email: string; firstName: string; lastName: string; temporaryPassword: string }
const emptyUser: UserInput = { username: '', email: '', firstName: '', lastName: '', temporaryPassword: '' };
const required = (label: string) => (v: string) => (v.trim() ? null : `${label} es obligatorio`);

export function TenantsPage() {
  const tenants = useList<Tenant>('tenants', BASE);
  const [creating, setCreating] = useState(false);
  const [suspending, setSuspending] = useState<Tenant | null>(null);
  const [addingUser, setAddingUser] = useState<Tenant | null>(null);
  const userForm = useForm<UserInput>({
    initialValues: emptyUser,
    validate: {
      username: required('El usuario'),
      email: (v) => (/^\S+@\S+\.\S+$/.test(v) ? null : 'Correo no válido'),
      firstName: required('El nombre'),
      lastName: required('El apellido'),
      temporaryPassword: (v) => (v.length >= 8 ? null : 'Mínimo 8 caracteres'),
    },
  });
  const addUser = useAction<UserInput>('tenants', (api, values) =>
    api(`${BASE}/${addingUser?.id}/users`, { method: 'POST', body: JSON.stringify(values) }), 'Usuario creado');

  const form = useForm({
    initialValues: { name: '', slug: '' },
    validate: {
      name: (v) => (v.trim() ? null : 'El nombre es obligatorio'),
      slug: (v) => (/^[a-z0-9]+(-[a-z0-9]+)*$/.test(v) ? null : 'Solo minúsculas, números y guiones'),
    },
  });
  const create = useAction<{ name: string; slug: string }>('tenants', (api, values) =>
    api(BASE, { method: 'POST', body: JSON.stringify(values) }), 'Organización creada');
  const suspend = useAction<Tenant>('tenants', (api, tenant) => api(`${BASE}/${tenant.id}`, { method: 'DELETE' }), 'Organización suspendida');

  return (
    <>
      <PageHeader title="Organizaciones" action={
        <Button leftSection={<IconPlus size={16} />} onClick={() => setCreating(true)}>Nueva organización</Button>} />
      <DataTable rows={tenants.data} isLoading={tenants.isLoading} error={tenants.error} rowKey={(t) => t.id}
        emptyText="Todavía no hay organizaciones."
        columns={[
          { header: 'Nombre', render: (t) => t.name },
          { header: 'Identificador', render: (t) => t.slug },
          { header: 'Estado', render: (t) => <Badge color={t.status === 'ACTIVE' ? 'teal' : 'gray'}>{t.status === 'ACTIVE' ? 'Activa' : 'Suspendida'}</Badge> },
          { header: '', render: (t) => t.status === 'ACTIVE' && (
            <Group gap="xs" justify="flex-end">
              <ActionIcon variant="subtle" aria-label="Agregar usuario" onClick={() => setAddingUser(t)}><IconUserPlus size={16} /></ActionIcon>
              <ActionIcon variant="subtle" color="red" aria-label="Suspender" onClick={() => setSuspending(t)}><IconBan size={16} /></ActionIcon>
            </Group>) },
        ]} />
      <FormModal opened={creating} title="Nueva organización" submitLabel="Crear" loading={create.isPending}
        onClose={() => setCreating(false)}
        onSubmit={() => form.onSubmit((values) => create.mutate(values, { onSuccess: () => { setCreating(false); form.reset(); } }))()}>
        <TextInput label="Nombre" data-autofocus {...form.getInputProps('name')} />
        <TextInput label="Identificador" description="Ej.: papeleria-centro" {...form.getInputProps('slug')} />
      </FormModal>
      <FormModal opened={!!addingUser} title={`Nuevo usuario en ${addingUser?.name ?? ''}`} submitLabel="Crear" loading={addUser.isPending}
        onClose={() => { setAddingUser(null); userForm.reset(); }}
        onSubmit={() => userForm.onSubmit((values) => addUser.mutate(values, { onSuccess: () => { setAddingUser(null); userForm.reset(); } }))()}>
        <TextInput label="Usuario" data-autofocus {...userForm.getInputProps('username')} />
        <TextInput label="Correo" {...userForm.getInputProps('email')} />
        <TextInput label="Nombre" {...userForm.getInputProps('firstName')} />
        <TextInput label="Apellido" {...userForm.getInputProps('lastName')} />
        <PasswordInput label="Contraseña temporal" description="El usuario deberá cambiarla al entrar" {...userForm.getInputProps('temporaryPassword')} />
      </FormModal>
      <ConfirmModal opened={!!suspending} title="Suspender organización" confirmLabel="Suspender" loading={suspend.isPending}
        message={`¿Suspender "${suspending?.name}"? Sus usuarios dejarán de poder operar.`}
        onClose={() => setSuspending(null)}
        onConfirm={() => suspending && suspend.mutate(suspending, { onSuccess: () => setSuspending(null) })} />
    </>
  );
}
