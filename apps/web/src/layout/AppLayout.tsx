import { AppShell, Burger, Button, Group, NavLink, Text } from '@mantine/core';
import { useDisclosure } from '@mantine/hooks';
import { IconBox, IconBuilding, IconLogout, IconPackages, IconReceipt, IconSettings } from '@tabler/icons-react';
import { NavLink as RouterLink, Outlet } from 'react-router-dom';
import { useAuth } from '../auth/AuthProvider';

const links = [
  { to: '/tenants', label: 'Organizaciones', icon: IconBuilding, roles: ['PLATFORM_ADMIN'] },
  { to: '/products', label: 'Productos', icon: IconBox, roles: [] as string[] }, // any signed-in user
  { to: '/inventory', label: 'Inventario', icon: IconPackages, roles: [] as string[] },
  { to: '/orders', label: 'Pedidos', icon: IconReceipt, roles: [] as string[] },
  { to: '/config', label: 'Configuración', icon: IconSettings, roles: [] as string[] },
];

export function AppLayout() {
  const [opened, { toggle }] = useDisclosure();
  const { username, hasAnyRole, logout } = useAuth();
  const visible = links.filter((link) => link.roles.length === 0 || hasAnyRole(...link.roles));

  return (
    <AppShell header={{ height: 56 }} navbar={{ width: 220, breakpoint: 'sm', collapsed: { mobile: !opened } }} padding="md">
      <AppShell.Header>
        <Group h="100%" px="md" justify="space-between">
          <Group>
            <Burger opened={opened} onClick={toggle} hiddenFrom="sm" size="sm" aria-label="Abrir menú" />
            <Text fw={700}>OmniSync OS</Text>
          </Group>
          <Group gap="sm">
            <Text size="sm" c="dimmed">{username}</Text>
            <Button variant="subtle" size="xs" leftSection={<IconLogout size={16} />} onClick={logout}>Salir</Button>
          </Group>
        </Group>
      </AppShell.Header>
      <AppShell.Navbar p="xs">
        {visible.map(({ to, label, icon: Icon }) => (
          <NavLink key={to} component={RouterLink} to={to} label={label} leftSection={<Icon size={18} />} onClick={toggle} />
        ))}
      </AppShell.Navbar>
      <AppShell.Main>
        <Outlet />
      </AppShell.Main>
    </AppShell>
  );
}
