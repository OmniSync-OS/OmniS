import { ActionIcon, Button, Group, Textarea, TextInput } from '@mantine/core';
import { useForm } from '@mantine/form';
import { IconEdit, IconPlus, IconTrash } from '@tabler/icons-react';
import { useState } from 'react';
import { useAuth } from '../../auth/AuthProvider';
import { useAction, useList } from '../../api/useResource';
import { ConfirmModal } from '../../components/ConfirmModal';
import { DataTable } from '../../components/DataTable';
import { FormModal } from '../../components/FormModal';
import { PageHeader } from '../../components/PageHeader';

const BASE = '/api/v1/config/settings';

interface Setting { key: string; value: string; updatedAt?: string }
type SettingInput = { key: string; value: string };

function SettingForm({ setting, loading, onSubmit, onClose }: {
  setting: Setting | null; loading: boolean; onSubmit: (v: SettingInput) => void; onClose: () => void;
}) {
  const form = useForm<SettingInput>({
    initialValues: { key: setting?.key ?? '', value: setting?.value ?? '' },
    validate: { key: (v) => (v.trim() ? null : 'La clave es obligatoria') },
  });
  return (
    <FormModal opened title={setting ? 'Editar parámetro' : 'Nuevo parámetro'} submitLabel="Guardar" loading={loading}
      onSubmit={() => form.onSubmit(onSubmit)()} onClose={onClose}>
      <TextInput label="Clave" disabled={!!setting} data-autofocus={!setting} {...form.getInputProps('key')} />
      <Textarea label="Valor" autosize minRows={2} maxLength={4096} data-autofocus={!!setting} {...form.getInputProps('value')} />
    </FormModal>
  );
}

export function ConfigPage() {
  const { hasAnyRole } = useAuth();
  const canWrite = hasAnyRole('CONFIG_MANAGER', 'PLATFORM_ADMIN');
  const settings = useList<Setting>('settings', BASE);
  const [editing, setEditing] = useState<Setting | 'new' | null>(null);
  const [deleting, setDeleting] = useState<Setting | null>(null);

  const save = useAction<SettingInput>('settings', (api, { key, value }) =>
    api(`${BASE}/${encodeURIComponent(key.trim())}`, { method: 'PUT', body: JSON.stringify({ value }) }), 'Parámetro guardado');
  const remove = useAction<Setting>('settings', (api, s) =>
    api(`${BASE}/${encodeURIComponent(s.key)}`, { method: 'DELETE' }), 'Parámetro eliminado');

  return (
    <>
      <PageHeader title="Configuración" action={canWrite && (
        <Button leftSection={<IconPlus size={16} />} onClick={() => setEditing('new')}>Nuevo parámetro</Button>
      )} />
      <DataTable rows={settings.data} isLoading={settings.isLoading} error={settings.error} rowKey={(s) => s.key}
        emptyText="Todavía no hay parámetros."
        columns={[
          { header: 'Clave', render: (s) => s.key },
          { header: 'Valor', render: (s) => s.value },
          { header: 'Actualizado', render: (s) => (s.updatedAt ? new Date(s.updatedAt).toLocaleString() : '') },
          ...(canWrite ? [{ header: '', render: (s: Setting) => (
            <Group gap="xs" justify="flex-end">
              <ActionIcon variant="subtle" aria-label="Editar" onClick={() => setEditing(s)}><IconEdit size={16} /></ActionIcon>
              <ActionIcon variant="subtle" color="red" aria-label="Eliminar" onClick={() => setDeleting(s)}><IconTrash size={16} /></ActionIcon>
            </Group>) }] : []),
        ]} />
      {editing && (
        <SettingForm setting={editing === 'new' ? null : editing} loading={save.isPending}
          onClose={() => setEditing(null)}
          onSubmit={(values) => save.mutate(values, { onSuccess: () => setEditing(null) })} />
      )}
      <ConfirmModal opened={!!deleting} title="Eliminar parámetro" confirmLabel="Eliminar" loading={remove.isPending}
        message={`¿Eliminar "${deleting?.key}"?`} onClose={() => setDeleting(null)}
        onConfirm={() => deleting && remove.mutate(deleting, { onSuccess: () => setDeleting(null) })} />
    </>
  );
}
