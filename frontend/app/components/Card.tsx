import React, { ReactNode } from "react";
import { View, StyleSheet, ViewStyle } from "react-native";

type CardProps = {
  children: ReactNode;
  backgroundColor?: string;
  style?: ViewStyle;
};

export default function Card({
  children,
  backgroundColor = "#eafaf1", // default light green
  style,
}: CardProps) {
  return (
    <View style={[styles.card, { backgroundColor }, style]}>{children}</View>
  );
}

const styles = StyleSheet.create({
  card: {
    borderRadius: 12,
    padding: 16,
    minWidth: 120,
    minHeight: 120,
    justifyContent: "center",
    alignItems: "center",
    shadowColor: "#000",
    shadowOpacity: 0.1,
    shadowOffset: { width: 0, height: 2 },
    shadowRadius: 4,
    elevation: 3,
  },
});
