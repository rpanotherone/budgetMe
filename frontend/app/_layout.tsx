import { Stack } from "expo-router";
import { UserProvider } from "./context/UserContext";
import Header from "./components/Header";

export default function RootLayout() {
  return (
    <UserProvider>
      <Stack
        screenOptions={{
          header: () => <Header />, // 👈 our custom header globally
        }}
      />
    </UserProvider>
  );
}
