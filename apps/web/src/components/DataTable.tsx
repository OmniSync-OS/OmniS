import { Alert, Skeleton, Table, Text } from '@mantine/core';
import type { ReactNode } from 'react';

export interface Column<T> {
  header: string;
  render: (row: T) => ReactNode;
}

interface Props<T> {
  columns: Column<T>[];
  rows?: T[];
  rowKey: (row: T) => string;
  isLoading: boolean;
  error?: Error | null;
  emptyText: string;
}

/** Table with loading, error and empty states, reused by every list screen. */
export function DataTable<T>({ columns, rows, rowKey, isLoading, error, emptyText }: Props<T>) {
  if (error) return <Alert color="red" title="No se pudo cargar">{error.message}</Alert>;
  if (isLoading) return <Skeleton height={160} radius="md" />;
  if (!rows?.length) return <Text c="dimmed" ta="center" py="xl">{emptyText}</Text>;
  return (
    <Table.ScrollContainer minWidth={500}>
      <Table striped highlightOnHover verticalSpacing="sm">
        <Table.Thead>
          <Table.Tr>{columns.map((c) => <Table.Th key={c.header}>{c.header}</Table.Th>)}</Table.Tr>
        </Table.Thead>
        <Table.Tbody>
          {rows.map((row) => (
            <Table.Tr key={rowKey(row)}>
              {columns.map((c) => <Table.Td key={c.header}>{c.render(row)}</Table.Td>)}
            </Table.Tr>
          ))}
        </Table.Tbody>
      </Table>
    </Table.ScrollContainer>
  );
}
