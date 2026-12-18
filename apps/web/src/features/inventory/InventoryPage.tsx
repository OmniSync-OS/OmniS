import { ActionIcon, Button, Group, NumberInput, TextInput } from '@mantine/core';
import { useForm } from '@mantine/form';
import { IconAdjustments, IconEdit, IconPlus } from '@tabler/icons-react';
import { useState } from 'react';
import { useAuth } from '../../auth/AuthProvider';
import { useAction, useList } from '../../api/useResource';
import { DataTable } from '../../components/DataTable';
import { FormModal } from '../../components/FormModal';
import { PageHeader } from '../../components/PageHeader';

const BASE = '/api/v1/inventory/stock';

interface Stock { branchId: string; sku: string; quantity: number; updatedAt?: string }
type Mode = { kind: 'set'; stock: Stock | null } | { kind: 'adjust'; stock: Stock };
type FormValues = { branchId: string; sku: string; quantity: number; delta: number };

const path = (s: { branchId: string; sku: string }) => `${BASE}/${encodeURIComponent(s.branchId.trim())}/${encodeURIComponent(s.sku.trim())}`;

function StockForm({ mode, loading, onSubmit, onClose }: {
  mode: Mode; loading: boolean; onSubmit: (v: FormValues) => void; onClose: () => void;
}) {
  const { stock } = mode;
  const adjust = mode.kind === 'adjust';
  const form = useForm<FormValues>({
    initialValues: { branchId: stock?.branchId ?? '', sku: stock?.sku ?? '', quantity: stock?.quantity ?? 0, delta: 0 },
    validate: {
      branchId: (v) => (v.trim() ? null : 'La sucursal es obligatoria'),
      sku: (v) => (v.trim() ? null : 'El SKU es obligatorio'),
      quantity: (v) => (adjust || v >= 0 ? null : 'No puede ser negativa'),
      delta: (v) => (!adjust || v !== 0 ? null : 'El ajuste no puede ser 0'),
    },
  });
  return (
    <FormModal opened title={adjust ? 'Ajustar stock' : stock ? 'Fijar cantidad' : 'Nuevo stock'} submitLabel="Guardar"
      loading={loading} onSubmit={() => form.onSubmit(onSubmit)()} onClose={onClose}>
      <TextInput label="Sucursal" disabled={!!stock} data-autofocus={!stock} {...form.getInputProps('branchId')} />
      <TextInput label="SKU" disabled={!!stock} {...form.getInputProps('sku')} />
      {adjust
        ? <NumberInput label="Ajuste (+ entra, − sale)" allowDecimal={false} data-autofocus {...form.getInputProps('delta')} />
        : <NumberInput label="Cantidad" min={0} allowDecimal={false} {...form.getInputProps('quantity')} />}
    </FormModal>
  );
}

export function InventoryPage() {
  const { hasAnyRole } = useAuth();
  const canWrite = hasAnyRole('INVENTORY_MANAGER', 'PLATFORM_ADMIN');
  const stock = useList<Stock>('stock', BASE);
  const [mode, setMode] = useState<Mode | null>(null);

  const save = useAction<FormValues>('stock', (api, v) =>
    mode?.kind === 'adjust'
      ? api(`${path(v)}/adjustments`, { method: 'POST', body: JSON.stringify({ delta: v.delta }) })
      : api(path(v), { method: 'PUT', body: JSON.stringify({ quantity: v.quantity }) }), 'Stock actualizado');

  return (
    <>
      <PageHeader title="Inventario" action={canWrite && (
        <Button leftSection={<IconPlus size={16} />} onClick={() => setMode({ kind: 'set', stock: null })}>Nuevo stock</Button>
      )} />
      <DataTable rows={stock.data} isLoading={stock.isLoading} error={stock.error} rowKey={(s) => `${s.branchId}/${s.sku}`}
        emptyText="Todavía no hay stock registrado."
        columns={[
          { header: 'Sucursal', render: (s) => s.branchId },
          { header: 'SKU', render: (s) => s.sku },
          { header: 'Cantidad', render: (s) => s.quantity },
          { header: 'Actualizado', render: (s) => (s.updatedAt ? new Date(s.updatedAt).toLocaleString() : '') },
          ...(canWrite ? [{ header: '', render: (s: Stock) => (
            <Group gap="xs" justify="flex-end">
              <ActionIcon variant="subtle" aria-label="Fijar cantidad" onClick={() => setMode({ kind: 'set', stock: s })}><IconEdit size={16} /></ActionIcon>
              <ActionIcon variant="subtle" aria-label="Ajustar" onClick={() => setMode({ kind: 'adjust', stock: s })}><IconAdjustments size={16} /></ActionIcon>
            </Group>) }] : []),
        ]} />
      {mode && (
        <StockForm mode={mode} loading={save.isPending} onClose={() => setMode(null)}
          onSubmit={(values) => save.mutate(values, { onSuccess: () => setMode(null) })} />
      )}
    </>
  );
}
