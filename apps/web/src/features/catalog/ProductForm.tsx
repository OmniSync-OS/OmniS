import { NumberInput, TextInput, Textarea } from '@mantine/core';
import { useForm } from '@mantine/form';
import { FormModal } from '../../components/FormModal';

export interface Product {
  id: string;
  sku: string;
  name: string;
  description?: string;
  price: number;
}
export type ProductInput = Omit<Product, 'id'>;

interface Props {
  opened: boolean;
  product: Product | null; // null = create
  loading: boolean;
  onSubmit: (values: ProductInput) => void;
  onClose: () => void;
}

export function ProductForm({ opened, product, loading, onSubmit, onClose }: Props) {
  const form = useForm<ProductInput>({
    initialValues: { sku: product?.sku ?? '', name: product?.name ?? '', description: product?.description ?? '', price: product?.price ?? 0 },
    validate: {
      sku: (v) => (v.trim() ? null : 'El SKU es obligatorio'),
      name: (v) => (v.trim() ? null : 'El nombre es obligatorio'),
      price: (v) => (v > 0 ? null : 'El precio debe ser mayor a cero'),
    },
  });

  return (
    <FormModal opened={opened} title={product ? 'Editar producto' : 'Nuevo producto'} submitLabel="Guardar" loading={loading}
      onSubmit={() => form.onSubmit(onSubmit)()} onClose={onClose}>
      <TextInput label="SKU" data-autofocus {...form.getInputProps('sku')} />
      <TextInput label="Nombre" {...form.getInputProps('name')} />
      <Textarea label="Descripción" autosize minRows={2} {...form.getInputProps('description')} />
      <NumberInput label="Precio" min={0} decimalScale={2} prefix="$" {...form.getInputProps('price')} />
    </FormModal>
  );
}
