import { Button, Group, Modal, Stack } from '@mantine/core';
import type { ReactNode } from 'react';

interface Props {
  opened: boolean;
  title: string;
  submitLabel: string;
  loading?: boolean;
  onSubmit: () => void;
  onClose: () => void;
  children: ReactNode;
}

/** Modal shell for create/edit forms: Enter submits, the button shows progress. */
export function FormModal({ opened, title, submitLabel, loading, onSubmit, onClose, children }: Props) {
  return (
    <Modal opened={opened} onClose={onClose} title={title} centered>
      <form onSubmit={(event) => { event.preventDefault(); onSubmit(); }}>
        <Stack>
          {children}
          <Group justify="flex-end" mt="sm">
            <Button variant="default" onClick={onClose}>Cancelar</Button>
            <Button type="submit" loading={loading}>{submitLabel}</Button>
          </Group>
        </Stack>
      </form>
    </Modal>
  );
}
