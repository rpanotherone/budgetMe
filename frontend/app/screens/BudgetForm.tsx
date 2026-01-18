import { Ionicons } from "@expo/vector-icons";
import { useLocalSearchParams, useRouter } from "expo-router";
import React, { useEffect, useState } from "react";
import {
    FlatList,
    Modal,
    StyleSheet,
    Text,
    TextInput,
    TouchableOpacity,
    View,
} from "react-native";
import { categoriesData } from "../data/categoriesData";
import { addBudget, getBudgets, updateBudget } from "../logic/budgetLogic";

export default function BudgetForm() {
  const router = useRouter();
  const { id } = useLocalSearchParams(); // ✅ detect edit mode
  const currentDate = new Date();

  // Form states
  const [name, setName] = useState("");
  const [category, setCategory] = useState<any>(null);
  const [amount, setAmount] = useState("");
  const [month, setMonth] = useState(currentDate.getMonth() + 1);
  const [year, setYear] = useState(currentDate.getFullYear());

  // Dropdown visibility
  const [categoryModal, setCategoryModal] = useState(false);
  const [monthModal, setMonthModal] = useState(false);
  const [yearModal, setYearModal] = useState(false);

  const months = [
    "January", "February", "March", "April", "May", "June",
    "July", "August", "September", "October", "November", "December",
  ];
  const years = Array.from({ length: 10 }, (_, i) => currentDate.getFullYear() - 5 + i);

  // ✅ Pre-fill if editing
  useEffect(() => {
    if (id) {
      const existing = getBudgets().find((b) => b.id === id);
      if (existing) {
        setName(existing.name);
        setCategory(categoriesData.find((c) => c.id === existing.category) || null);
        setAmount(existing.amount.toString());
        setMonth(existing.month);
        setYear(existing.year);
      }
    }
  }, [id]);

  const handleSave = () => {
    if (!name || !category || !amount) {
      alert("Please fill all fields");
      return;
    }

    if (id) {
      updateBudget(id as string, {
        name,
        category: category.id,
        amount: parseFloat(amount),
        month,
        year,
      });
      alert("Budget Updated!");
    } else {
      addBudget({
        name,
        category: category.id,
        amount: parseFloat(amount),
        month,
        year,
      });
      alert("Budget Added!");
    }

    router.back();
  };

  return (
    <View style={styles.container}>
      <Text style={styles.label}>Budget Name</Text>
      <TextInput
        style={styles.input}
        placeholder="Enter budget name"
        value={name}
        onChangeText={setName}
      />

      <Text style={styles.label}>Category</Text>
      <TouchableOpacity
        style={styles.dropdown}
        onPress={() => setCategoryModal(true)}
      >
        <Text>{category ? category.name : "Select Category"}</Text>
      </TouchableOpacity>

      <Text style={styles.label}>Amount</Text>
      <TextInput
        style={styles.input}
        placeholder="Enter amount"
        value={amount}
        keyboardType="numeric"
        onChangeText={setAmount}
      />

      <Text style={styles.label}>Month</Text>
      <TouchableOpacity
        style={styles.dropdown}
        onPress={() => setMonthModal(true)}
      >
        <Text>{months[month - 1]}</Text>
      </TouchableOpacity>

      <Text style={styles.label}>Year</Text>
      <TouchableOpacity
        style={styles.dropdown}
        onPress={() => setYearModal(true)}
      >
        <Text>{year}</Text>
      </TouchableOpacity>

      <TouchableOpacity style={styles.saveBtn} onPress={handleSave}>
        <Text style={styles.saveText}>Save</Text>
      </TouchableOpacity>

      {/* Category Modal */}
      <Modal visible={categoryModal} transparent animationType="fade">
        <TouchableOpacity
          style={styles.modalOverlay}
          onPress={() => setCategoryModal(false)}
        >
          <View style={styles.modalContent}>
            <FlatList
              data={categoriesData}
              keyExtractor={(item) => item.id}
              renderItem={({ item }) => (
                <TouchableOpacity
                  style={styles.modalItem}
                  onPress={() => {
                    setCategory(item);
                    setCategoryModal(false);
                  }}
                >
                  <Ionicons name={item.icon as any} size={20} />
                  <Text style={{ marginLeft: 10 }}>{item.name}</Text>
                </TouchableOpacity>
              )}
            />
          </View>
        </TouchableOpacity>
      </Modal>

      {/* Month Modal */}
      <Modal visible={monthModal} transparent animationType="fade">
        <TouchableOpacity
          style={styles.modalOverlay}
          onPress={() => setMonthModal(false)}
        >
          <View style={styles.modalContent}>
            {months.map((m, index) => (
              <TouchableOpacity
                key={index}
                style={styles.modalItem}
                onPress={() => {
                  setMonth(index + 1);
                  setMonthModal(false);
                }}
              >
                <Text>{m}</Text>
              </TouchableOpacity>
            ))}
          </View>
        </TouchableOpacity>
      </Modal>

      {/* Year Modal */}
      <Modal visible={yearModal} transparent animationType="fade">
        <TouchableOpacity
          style={styles.modalOverlay}
          onPress={() => setYearModal(false)}
        >
          <View style={styles.modalContent}>
            {years.map((y) => (
              <TouchableOpacity
                key={y}
                style={styles.modalItem}
                onPress={() => {
                  setYear(y);
                  setYearModal(false);
                }}
              >
                <Text>{y}</Text>
              </TouchableOpacity>
            ))}
          </View>
        </TouchableOpacity>
      </Modal>
    </View>
  );
}

const styles = StyleSheet.create({
  container: { flex: 1, padding: 16, backgroundColor: "#fff" },
  label: { fontSize: 16, fontWeight: "600", marginVertical: 8 },
  input: {
    borderWidth: 1,
    borderColor: "#ccc",
    borderRadius: 6,
    padding: 10,
    marginBottom: 12,
  },
  dropdown: {
    borderWidth: 1,
    borderColor: "#ccc",
    borderRadius: 6,
    padding: 12,
    marginBottom: 12,
    backgroundColor: "#f9f9f9",
  },
  saveBtn: {
    backgroundColor: "#2ecc71",
    padding: 14,
    borderRadius: 8,
    alignItems: "center",
    marginTop: 20,
  },
  saveText: { color: "#fff", fontSize: 16, fontWeight: "600" },
  modalOverlay: {
    flex: 1,
    backgroundColor: "rgba(0,0,0,0.3)",
    justifyContent: "center",
    alignItems: "center",
  },
  modalContent: {
    width: "80%",
    backgroundColor: "#fff",
    borderRadius: 8,
    padding: 16,
    maxHeight: "60%",
  },
  modalItem: {
    flexDirection: "row",
    alignItems: "center",
    paddingVertical: 10,
  },
});
