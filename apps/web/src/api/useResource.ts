import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { notifications } from '@mantine/notifications';
import { useApi } from './useApi';

/** List query for a collection endpoint. */
export function useList<T>(key: string, path: string) {
  const api = useApi();
  return useQuery({ queryKey: [key], queryFn: () => api<T[]>(path) });
}

/** Mutation that refreshes the list and tells the user what happened. */
export function useAction<TInput, TOutput = unknown>(
  key: string,
  run: (api: ReturnType<typeof useApi>, input: TInput) => Promise<TOutput>,
  successMessage: string,
) {
  const api = useApi();
  const client = useQueryClient();
  return useMutation({
    mutationFn: (input: TInput) => run(api, input),
    onSuccess: () => {
      void client.invalidateQueries({ queryKey: [key] });
      notifications.show({ color: 'teal', message: successMessage });
    },
    onError: (error: Error) => notifications.show({ color: 'red', title: 'No se pudo completar', message: error.message }),
  });
}
