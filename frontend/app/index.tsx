import React from "react";
import { Stack } from "expo-router";
import Header from "./components/Header";
import Home from "./screens/Home";

export default function Index() {
  return (
    <>
      <Stack.Screen
        options={{
          header: () => <Header />,
        }}
      />
      <Home />
    </>
  );
}
