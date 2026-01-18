import { Ionicons } from "@expo/vector-icons";
import { useRouter } from "expo-router";
import React from "react";
import { StyleSheet, TouchableOpacity } from "react-native";

type AddButtonProps = {
  route?: string;            // optional: navigate to a route
  onPress?: () => void;      // optional: custom handler
};

export default function AddButton({ route, onPress }: AddButtonProps) {
  const router = useRouter();

  const handlePress = () => {
    if (onPress) {
      onPress();
    } else if (route) {
      router.push(route as any);
    }
  };

  return (
    <TouchableOpacity style={styles.addButton} onPress={handlePress}>
      <Ionicons name="add" size={32} color="#fff" />
    </TouchableOpacity>
  );
}

const styles = StyleSheet.create({
  addButton: {
    position: "absolute",
    bottom: 20,
    right: 20,
    backgroundColor: "#2ecc71",
    borderRadius: 12,
    padding: 16,
    elevation: 4,
  },
});
