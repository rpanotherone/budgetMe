import React from "react";
import {
  Modal,
  TouchableOpacity,
  View,
  Text,
  StyleSheet,
} from "react-native";
import { Ionicons } from "@expo/vector-icons";

type Action = {
  label: string;
  icon: string;
  color?: string;
  onPress: () => void;
};

type ActionModalProps = {
  visible: boolean;
  onClose: () => void;
  actions: Action[];
};

export default function ActionModal({ visible, onClose, actions }: ActionModalProps) {
  return (
    <Modal
      visible={visible}
      transparent
      animationType="fade"
      onRequestClose={onClose}
    >
      <TouchableOpacity
        style={styles.overlay}
        activeOpacity={1}
        onPress={onClose}
      >
        <View style={styles.modal}>
          {actions.map((action, index) => (
            <TouchableOpacity
              key={index}
              style={styles.modalItem}
              onPress={() => {
                onClose();
                action.onPress();
              }}
            >
              <Ionicons
                name={action.icon as any}
                size={20}
                color={action.color || "#333"}
              />
              <Text style={[styles.modalText, { color: action.color || "#333" }]}>
                {action.label}
              </Text>
            </TouchableOpacity>
          ))}
        </View>
      </TouchableOpacity>
    </Modal>
  );
}

const styles = StyleSheet.create({
  overlay: {
    flex: 1,
    backgroundColor: "rgba(0,0,0,0.2)",
    justifyContent: "center",
    alignItems: "center",
  },
  modal: {
    backgroundColor: "#fff",
    padding: 16,
    borderRadius: 12,
    width: 200,
    elevation: 5,
  },
  modalItem: {
    flexDirection: "row",
    alignItems: "center",
    paddingVertical: 10,
    gap: 10,
  },
  modalText: {
    fontSize: 16,
    color: "#333",
  },
});
