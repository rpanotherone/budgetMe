// import type from expo-router
import type { Href } from "expo-router";

export type HomeItem = {
  id: string;
  name: string;
  route: Href;   // 👈 route must match expo-router's type
  color: string;
};

export const homeData: { items: HomeItem[] } = {
  items: [
    { id: "1", name: "Categories", route: "/screens/Categories", color: "#c8e6c9" },
    { id: "2", name: "Budgeting", route: "/screens/Budgeting", color: "#e3f2fd" },
    { id: "3", name: "Expences", route: "/screens/Expences", color: "#fff3e0" },
    { id: "4", name: "Dashboard", route: "/screens/Dashboard", color: "#f3e5f5" },
  ],
};
