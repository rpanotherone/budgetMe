import React, { useState, useContext } from "react";
import { View, Text, TouchableOpacity, StyleSheet, Modal } from "react-native";
import { Ionicons } from "@expo/vector-icons";
import { useRouter } from "expo-router";
import { SafeAreaView } from "react-native-safe-area-context";
import { UserContext } from "../context/UserContext";

export default function Header() {
  const [menuVisible, setMenuVisible] = useState(false);
  const { user } = useContext(UserContext);
  const router = useRouter();

  return (
    <SafeAreaView edges={["top"]} style={{ backgroundColor: "#fff" }}>
      <View style={styles.container}>
        {/* Left side */}
        <Text style={styles.title}>
          {user?.name ? `Hi, ${user.name}` : "Budget Me"} 
        </Text>

        {/* Right side menu button */}
        <TouchableOpacity onPress={() => setMenuVisible(true)}>
          <Ionicons name="menu" size={28} color="#333" />
        </TouchableOpacity>

        {/* Menu modal */}
        <Modal
          transparent
          animationType="fade"
          visible={menuVisible}
          onRequestClose={() => setMenuVisible(false)}
        >
          <TouchableOpacity
            style={styles.modalOverlay}
            onPress={() => setMenuVisible(false)}
            activeOpacity={1}
          >
            <View style={styles.menu}>
              <TouchableOpacity
                onPress={() => {
                  setMenuVisible(false);
                  router.push("/screens/Profile");
                }}
              >
                <Text style={styles.menuItem}>Profile</Text>
              </TouchableOpacity>

              <TouchableOpacity
                onPress={() => {
                  setMenuVisible(false);
                  router.push("/screens/Settings");
                }}
              >
                <Text style={styles.menuItem}>Settings</Text>
              </TouchableOpacity>
            </View>
          </TouchableOpacity>
        </Modal>
      </View>
    </SafeAreaView>
  );
}

const styles = StyleSheet.create({
  container: {
    height: 60,
    paddingHorizontal: 16,
    flexDirection: "row",
    justifyContent: "space-between",
    alignItems: "center",
    backgroundColor: "#fff",
    borderBottomWidth: 1,
    borderBottomColor: "#eee",
  },
  title: {
    fontSize: 20,
    fontWeight: "bold",
    color: "#2ecc71",
  },
  modalOverlay: {
    flex: 1,
    backgroundColor: "rgba(0,0,0,0.2)",
    justifyContent: "flex-start",
    alignItems: "flex-end",
  },
  menu: {
    backgroundColor: "#fff",
    marginTop: 60,
    marginRight: 10,
    borderRadius: 8,
    paddingVertical: 8,
    width: 150,
    shadowColor: "#000",
    shadowOpacity: 0.2,
    shadowOffset: { width: 0, height: 2 },
    shadowRadius: 4,
    elevation: 5,
  },
  menuItem: {
    fontSize: 16,
    paddingVertical: 10,
    paddingHorizontal: 16,
  },
});
