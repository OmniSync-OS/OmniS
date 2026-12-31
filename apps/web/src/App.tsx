import { Navigate, Route, Routes } from 'react-router-dom';
import { useAuth } from './auth/AuthProvider';
import { ConfigPage } from './features/config/ConfigPage';
import { InventoryPage } from './features/inventory/InventoryPage';
import { OrdersPage } from './features/orders/OrdersPage';
import { ProductsPage } from './features/catalog/ProductsPage';
import { TenantsPage } from './features/tenants/TenantsPage';
import { AppLayout } from './layout/AppLayout';

export function App() {
  const { hasAnyRole } = useAuth();
  const home = hasAnyRole('PLATFORM_ADMIN') ? '/tenants' : '/products';
  return (
    <Routes>
      <Route element={<AppLayout />}>
        {hasAnyRole('PLATFORM_ADMIN') && <Route path="/tenants" element={<TenantsPage />} />}
        <Route path="/products" element={<ProductsPage />} />
        <Route path="/inventory" element={<InventoryPage />} />
        <Route path="/orders" element={<OrdersPage />} />
        <Route path="/config" element={<ConfigPage />} />
        <Route path="*" element={<Navigate to={home} replace />} />
      </Route>
    </Routes>
  );
}
