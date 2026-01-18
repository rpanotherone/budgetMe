import { Ionicons } from "@expo/vector-icons";
import { useLocalSearchParams, useRouter } from "expo-router";
import React, { useState } from "react";
import {
    FlatList,
    Modal,
    StyleSheet,
    Text,
    TextInput,
    TouchableOpacity,
    TouchableWithoutFeedback,
    View,
} from "react-native";
import {
    addCategory,
    getCategoryById,
    updateCategory,
} from "../logic/categoryLogic";

// Commonly used icons
const iconOptions = [
  "fast-food",
  "cart",
  "car",
  "home",
  "bus",
  "subway",
  "airplane",
  "heart",
  "fitness",
  "game-controller",
  "shirt",
  "gift",
  "medkit",
  "school",
  "book",
  "laptop",
  "phone-portrait",
  "beer",
  "cafe",
  "briefcase",
  "wallet",
  "trending-up",
];

// Category types
const typeOptions = [
  "necessity",
  "comfort",
  "luxury",
  "future",
  "emergency",
  "income",
  "investment",
];

export default function CategoryForm() {
  const { id } = useLocalSearchParams();
  const router = useRouter();

  const existingCategory = id ? getCategoryById(id as string) : null;

  const [name, setName] = useState(existingCategory?.name || "");
  const [icon, setIcon] = useState(existingCategory?.icon || iconOptions[0]);
  const [type, setType] = useState(existingCategory?.type || typeOptions[0]);
  const [iconModalVisible, setIconModalVisible] = useState(false);
  const [typeModalVisible, setTypeModalVisible] = useState(false);

  const handleSubmit = () => {
    if (!name) return alert("Please enter category name");

    if (existingCategory) {
      updateCategory(existingCategory.id, { name, icon, type });
      alert("Category updated!");
    } else {
      addCategory({ name, icon, type });
      alert("Category added!");
    }

    router.back();
  };

  return (
    <View style={styles.container}>
      <Text style={styles.title}>
        {existingCategory ? "Edit Category" : "Add New Category"}
      </Text>

      {/* Name */}
      <TextInput
        style={styles.input}
        placeholder="Category Name"
        value={name}
        onChangeText={setName}
      />

      {/* Icon dropdown */}
      <TouchableOpacity
        style={styles.dropdown}
        onPress={() => setIconModalVisible(true)}
      >
        <Ionicons name={icon as any} size={22} color="#2ecc71" />
        <Text style={styles.dropdownText}>{icon}</Text>
      </TouchableOpacity>

      {/* Icon Modal */}
      <Modal visible={iconModalVisible} animationType="slide">
        <View style={styles.modalContainer}>
          <FlatList
            data={iconOptions}
            keyExtractor={(item) => item}
            numColumns={4}
            renderItem={({ item }) => (
              <TouchableOpacity
                style={styles.iconOption}
                onPress={() => {
                  setIcon(item);
                  setIconModalVisible(false);
                }}
              >
                <Ionicons name={item as any} size={28} color="#333" />
                <Text style={styles.iconLabel}>{item}</Text>
              </TouchableOpacity>
            )}
          />
          <TouchableOpacity
            style={styles.closeButton}
            onPress={() => setIconModalVisible(false)}
          >
            <Text style={styles.closeText}>Close</Text>
          </TouchableOpacity>
        </View>
      </Modal>

      {/* Type dropdown */}
      <TouchableOpacity
        style={styles.dropdown}
        onPress={() => setTypeModalVisible(true)}
      >
        <Text style={styles.dropdownText}>{type}</Text>
      </TouchableOpacity>

      {/* Type Modal with outside click close */}
      <Modal visible={typeModalVisible} animationType="fade" transparent>
        <TouchableWithoutFeedback onPress={() => setTypeModalVisible(false)}>
          <View style={styles.modalOverlay}>
            <TouchableWithoutFeedback>
              <View style={styles.typeModal}>
                {typeOptions.map((option) => (
                  <TouchableOpacity
                    key={option}
                    style={styles.typeOption}
                    onPress={() => {
                      setType(option);
                      setTypeModalVisible(false);
                    }}
                  >
                    <Text style={styles.typeText}>{option}</Text>
                  </TouchableOpacity>
                ))}
              </View>
            </TouchableWithoutFeedback>
          </View>
        </TouchableWithoutFeedback>
      </Modal>

      {/* Submit */}
      <TouchableOpacity style={styles.submitButton} onPress={handleSubmit}>
        <Text style={styles.submitText}>Save</Text>
      </TouchableOpacity>
    </View>
  );
}

const styles = StyleSheet.create({
  container: { flex: 1, padding: 16, backgroundColor: "#fff" },
  title: { fontSize: 20, fontWeight: "bold", marginBottom: 20 },
  input: {
    borderWidth: 1,
    borderColor: "#ddd",
    borderRadius: 8,
    padding: 12,
    fontSize: 16,
    marginBottom: 16,
  },
  dropdown: {
    flexDirection: "row",
    alignItems: "center",
    borderWidth: 1,
    borderColor: "#ddd",
    borderRadius: 8,
    padding: 12,
    marginBottom: 16,
  },
  dropdownText: { marginLeft: 8, fontSize: 16, color: "#333" },
  modalContainer: { flex: 1, padding: 20, backgroundColor: "#fff" },
  iconOption: {
    flex: 1 / 4,
    alignItems: "center",
    margin: 10,
  },
  iconLabel: { fontSize: 12, marginTop: 4, textAlign: "center" },
  closeButton: {
    marginTop: 20,
    alignSelf: "center",
    padding: 10,
    backgroundColor: "#2ecc71",
    borderRadius: 8,
  },
  closeText: { color: "#fff", fontWeight: "600" },
  modalOverlay: {
    flex: 1,
    justifyContent: "center",
    backgroundColor: "rgba(0,0,0,0.4)",
    padding: 20,
  },
  typeModal: {
    backgroundColor: "#fff",
    borderRadius: 8,
    padding: 16,
  },
  typeOption: { padding: 12 },
  typeText: { fontSize: 16, color: "#333" },
  submitButton: {
    marginTop: 24,
    backgroundColor: "#2ecc71",
    padding: 14,
    borderRadius: 8,
    alignItems: "center",
  },
  submitText: { color: "#fff", fontWeight: "600", fontSize: 16 },
});
