import { ActionIcon, Button, Group } from '@mantine/core';
import { IconEdit, IconPlus, IconTrash } from '@tabler/icons-react';
import { useState } from 'react';
import { useAuth } from '../../auth/AuthProvider';
import { useAction, useList } from '../../api/useResource';
import { ConfirmModal } from '../../components/ConfirmModal';
import { DataTable } from '../../components/DataTable';
import { PageHeader } from '../../components/PageHeader';
import { ProductForm, type Product, type ProductInput } from './ProductForm';

const BASE = '/api/v1/catalog/products';

export function ProductsPage() {
  const { hasAnyRole } = useAuth();
  const canWrite = hasAnyRole('CATALOG_MANAGER', 'PLATFORM_ADMIN');
  const products = useList<Product>('products', BASE);
  const [editing, setEditing] = useState<Product | 'new' | null>(null);
  const [deleting, setDeleting] = useState<Product | null>(null);

  const save = useAction<ProductInput>('products', (api, values) =>
    editing && editing !== 'new'
      ? api(`${BASE}/${editing.id}`, { method: 'PUT', body: JSON.stringify(values) })
      : api(BASE, { method: 'POST', body: JSON.stringify(values) }), 'Producto guardado');
  const remove = useAction<Product>('products', (api, product) => api(`${BASE}/${product.id}`, { method: 'DELETE' }), 'Producto eliminado');

  return (
    <>
      <PageHeader title="Productos" action={canWrite && (
        <Button leftSection={<IconPlus size={16} />} onClick={() => setEditing('new')}>Nuevo producto</Button>
      )} />
      <DataTable rows={products.data} isLoading={products.isLoading} error={products.error} rowKey={(p) => p.id}
        emptyText="Todavía no hay productos."
        columns={[
          { header: 'SKU', render: (p) => p.sku },
          { header: 'Nombre', render: (p) => p.name },
          { header: 'Precio', render: (p) => `$${Number(p.price).toFixed(2)}` },
          ...(canWrite ? [{ header: '', render: (p: Product) => (
            <Group gap="xs" justify="flex-end">
              <ActionIcon variant="subtle" aria-label="Editar" onClick={() => setEditing(p)}><IconEdit size={16} /></ActionIcon>
              <ActionIcon variant="subtle" color="red" aria-label="Eliminar" onClick={() => setDeleting(p)}><IconTrash size={16} /></ActionIcon>
            </Group>) }] : []),
        ]} />
      {editing && (
        <ProductForm opened product={editing === 'new' ? null : editing} loading={save.isPending}
          onClose={() => setEditing(null)}
          onSubmit={(values) => save.mutate(values, { onSuccess: () => setEditing(null) })} />
      )}
      <ConfirmModal opened={!!deleting} title="Eliminar producto" confirmLabel="Eliminar" loading={remove.isPending}
        message={`¿Eliminar "${deleting?.name}"? Esta acción no se puede deshacer.`}
        onClose={() => setDeleting(null)}
        onConfirm={() => deleting && remove.mutate(deleting, { onSuccess: () => setDeleting(null) })} />
    </>
  );
}
