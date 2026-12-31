import { ActionIcon, Badge, Button, Group, NumberInput, Text, TextInput } from '@mantine/core';
import { useForm } from '@mantine/form';
import { IconCheck, IconPlus, IconTrash, IconX } from '@tabler/icons-react';
import { useState } from 'react';
import { useAuth } from '../../auth/AuthProvider';
import { useAction, useList } from '../../api/useResource';
import { ConfirmModal } from '../../components/ConfirmModal';
import { DataTable } from '../../components/DataTable';
import { FormModal } from '../../components/FormModal';
import { PageHeader } from '../../components/PageHeader';

const BASE = '/api/v1/orders';

type Status = 'PENDING' | 'CONFIRMING' | 'CONFIRMED' | 'REJECTED' | 'CANCELLED';
interface Line { sku: string; quantity: number; unitPrice: number }
interface Order { id: string; branchId: string; status: Status; total: number; createdAt: string; lines: Line[] }
type FormValues = { branchId: string; lines: Line[] };

const STATUS: Record<Status, { label: string; color: string }> = {
  PENDING: { label: 'Pendiente', color: 'blue' },
  CONFIRMING: { label: 'Revisar stock', color: 'orange' },
  CONFIRMED: { label: 'Confirmado', color: 'teal' },
  REJECTED: { label: 'Sin stock', color: 'red' },
  CANCELLED: { label: 'Cancelado', color: 'gray' },
};

const emptyLine = (): Line => ({ sku: '', quantity: 1, unitPrice: 0 });

function OrderForm({ loading, onSubmit, onClose }: {
  loading: boolean; onSubmit: (v: FormValues) => void; onClose: () => void;
}) {
  const form = useForm<FormValues>({
    initialValues: { branchId: '', lines: [emptyLine()] },
    validate: {
      branchId: (v) => (v.trim() ? null : 'La sucursal es obligatoria'),
      lines: {
        sku: (v) => (v.trim() ? null : 'Obligatorio'),
        quantity: (v) => (v >= 1 ? null : 'Mínimo 1'),
        unitPrice: (v) => (typeof v === 'number' && v >= 0 ? null : 'No válido'),
      },
    },
  });
  return (
    <FormModal opened title="Nuevo pedido" submitLabel="Crear" loading={loading}
      onSubmit={() => form.onSubmit(onSubmit)()} onClose={onClose}>
      <TextInput label="Sucursal" data-autofocus {...form.getInputProps('branchId')} />
      {form.values.lines.map((_, i) => (
        <Group key={i} align="flex-start" wrap="nowrap" gap="xs">
          <TextInput label="SKU" {...form.getInputProps(`lines.${i}.sku`)} />
          <NumberInput label="Cantidad" w={90} min={1} allowDecimal={false} {...form.getInputProps(`lines.${i}.quantity`)} />
          <NumberInput label="Precio" w={100} min={0} decimalScale={2} {...form.getInputProps(`lines.${i}.unitPrice`)} />
          <ActionIcon variant="subtle" color="red" mt={28} aria-label="Quitar línea"
            disabled={form.values.lines.length === 1} onClick={() => form.removeListItem('lines', i)}>
            <IconTrash size={16} />
          </ActionIcon>
        </Group>
      ))}
      <Button variant="light" size="xs" leftSection={<IconPlus size={14} />}
        onClick={() => form.insertListItem('lines', emptyLine())}>Añadir línea</Button>
    </FormModal>
  );
}

export function OrdersPage() {
  const { hasAnyRole } = useAuth();
  const canWrite = hasAnyRole('ORDER_MANAGER', 'PLATFORM_ADMIN');
  // Confirming discounts stock with the same token, so Inventory must also allow it.
  const canConfirm = canWrite && hasAnyRole('INVENTORY_MANAGER', 'PLATFORM_ADMIN');
  const orders = useList<Order>('orders', BASE);
  const [creating, setCreating] = useState(false);
  const [cancelling, setCancelling] = useState<Order | null>(null);

  const create = useAction<FormValues>('orders', (api, v) =>
    api(BASE, {
      method: 'POST',
      body: JSON.stringify({ branchId: v.branchId.trim(), lines: v.lines.map((l) => ({ ...l, sku: l.sku.trim() })) }),
    }), 'Pedido creado');
  const confirm = useAction<Order>('orders', (api, o) => api(`${BASE}/${o.id}/confirm`, { method: 'POST' }), 'Pedido confirmado');
  const cancel = useAction<Order>('orders', (api, o) => api(`${BASE}/${o.id}/cancel`, { method: 'POST' }), 'Pedido cancelado');

  return (
    <>
      <PageHeader title="Pedidos" action={canWrite && (
        <Button leftSection={<IconPlus size={16} />} onClick={() => setCreating(true)}>Nuevo pedido</Button>
      )} />
      <DataTable rows={orders.data} isLoading={orders.isLoading} error={orders.error} rowKey={(o) => o.id}
        emptyText="Todavía no hay pedidos."
        columns={[
          { header: 'Fecha', render: (o) => new Date(o.createdAt).toLocaleString() },
          { header: 'Sucursal', render: (o) => o.branchId },
          { header: 'Productos', render: (o) => <Text size="sm">{o.lines.map((l) => `${l.quantity} × ${l.sku}`).join(', ')}</Text> },
          { header: 'Total', render: (o) => o.total.toFixed(2) },
          { header: 'Estado', render: (o) => <Badge color={STATUS[o.status].color}>{STATUS[o.status].label}</Badge> },
          ...(canWrite ? [{ header: '', render: (o: Order) => o.status === 'PENDING' && (
            <Group gap="xs" justify="flex-end" wrap="nowrap">
              {canConfirm && (
                <ActionIcon variant="subtle" color="teal" aria-label="Confirmar pedido" disabled={confirm.isPending}
                  // A failed confirmation also changes the status, so the list is reloaded either way.
                  onClick={() => confirm.mutate(o, { onError: () => void orders.refetch() })}>
                  <IconCheck size={16} />
                </ActionIcon>
              )}
              <ActionIcon variant="subtle" color="red" aria-label="Cancelar pedido" onClick={() => setCancelling(o)}>
                <IconX size={16} />
              </ActionIcon>
            </Group>) }] : []),
        ]} />
      {creating && (
        <OrderForm loading={create.isPending} onClose={() => setCreating(false)}
          onSubmit={(values) => create.mutate(values, { onSuccess: () => setCreating(false) })} />
      )}
      <ConfirmModal opened={!!cancelling} title="Cancelar pedido" confirmLabel="Cancelar pedido"
        message="El pedido quedará cancelado y no se podrá confirmar." loading={cancel.isPending}
        onClose={() => setCancelling(null)}
        onConfirm={() => cancelling && cancel.mutate(cancelling, { onSuccess: () => setCancelling(null) })} />
    </>
  );
}
