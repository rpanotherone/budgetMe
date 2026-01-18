import { Ionicons } from "@expo/vector-icons";
import { useRouter } from "expo-router";
import React, { useState } from "react";
import {
  FlatList,
  StyleSheet,
  Text,
  TouchableOpacity,
  View,
} from "react-native";
import AddButton from "../components/AddButton";
import { categoriesData } from "../data/categoriesData";
import { getExpences } from "../logic/expenceLogic";

export default function Expences() {
  const router = useRouter();
  const currentYear = new Date().getFullYear();
  const currentMonth = new Date().getMonth() + 1;

  const [selectedYear, setSelectedYear] = useState(currentYear);
  const [selectedMonth, setSelectedMonth] = useState(currentMonth);
  const [page, setPage] = useState(1);

  const itemsPerPage = 10;
  const months = [
    "January", "February", "March", "April", "May", "June",
    "July", "August", "September", "October", "November", "December",
  ];

  const filteredData = getExpences()
    .filter((item) => item.year === selectedYear && item.month === selectedMonth)
    .sort((a, b) => Number(b.id) - Number(a.id));

  const totalPages = Math.ceil(filteredData.length / itemsPerPage);
  const paginatedData = filteredData.slice(
    (page - 1) * itemsPerPage,
    page * itemsPerPage
  );

  const prevYear = () => setSelectedYear((y) => y - 1);
  const nextYear = () => setSelectedYear((y) => y + 1);
  const prevMonth = () => setSelectedMonth((m) => (m > 1 ? m - 1 : 12));
  const nextMonth = () => setSelectedMonth((m) => (m < 12 ? m + 1 : 1));

  const getCategoryDetails = (id: string) => {
    return categoriesData.find((c) => c.id === id);
  };

  const formatDateTime = (date: Date) => {
    const d = new Date(date);
    const day = d.getDate().toString().padStart(2, "0");
    const month = (d.getMonth() + 1).toString().padStart(2, "0");
    const year = d.getFullYear();
    const hours = d.getHours().toString().padStart(2, "0");
    const minutes = d.getMinutes().toString().padStart(2, "0");
    return `${day}/${month}/${year} ${hours}:${minutes}`;
  };


  return (
    <View style={styles.container}>
      {/* Year Selector */}
      <View style={styles.selectorRow}>
        <TouchableOpacity onPress={prevYear}>
          <Ionicons name="chevron-back" size={24} color="#2ecc71" />
        </TouchableOpacity>
        <Text style={styles.selectorText}>{selectedYear}</Text>
        <TouchableOpacity onPress={nextYear}>
          <Ionicons name="chevron-forward" size={24} color="#2ecc71" />
        </TouchableOpacity>
      </View>

      {/* Month Selector */}
      <View style={styles.selectorRow}>
        <TouchableOpacity onPress={prevMonth}>
          <Ionicons name="chevron-back" size={20} color="#2ecc71" />
        </TouchableOpacity>
        <Text style={styles.selectorText}>{months[selectedMonth - 1]}</Text>
        <TouchableOpacity onPress={nextMonth}>
          <Ionicons name="chevron-forward" size={20} color="#2ecc71" />
        </TouchableOpacity>
      </View>

      {/* Table Header */}
      <View style={styles.tableHeader}>
        <Text style={styles.headerText}>Name</Text>
        <Text style={styles.headerText}>Category</Text>
        <Text style={styles.headerText}>Amount</Text>
        <Text style={styles.headerText}>Spent At</Text>
        <Text style={styles.headerText}>Edit</Text>
      </View>

      {/* Table Body */}
      <FlatList
        data={paginatedData}
        keyExtractor={(item) => item.id.toString()}
        renderItem={({ item }) => {
          const category = getCategoryDetails(item.category);
          return (
            <View style={styles.tableRow}>
              <Text style={styles.cell}>{item.name}</Text>
              <View style={[styles.cell, styles.categoryCell]}>
                {category ? (
                  <>
                    <Ionicons name={category.icon as any} size={16} color="#555" />
                    <Text style={{ marginLeft: 4 }}>{category.name}</Text>
                  </>
                ) : (
                  <Text>—</Text>
                )}
              </View>
              <Text style={styles.cell}>{item.amount}</Text>
              <Text style={styles.cell}>{formatDateTime(item.createdOn)}</Text>



              {/* ✅ Edit Button */}
              <TouchableOpacity
                style={styles.editBtn}
                onPress={() =>
                  router.push({
                    pathname: "/screens/ExpenceForm",
                    params: { id: item.id },
                  })
                }
              >
                <Ionicons name="create-outline" size={20} color="#2980b9" />
              </TouchableOpacity>
            </View>
          );
        }}
      />

      {/* Paginator */}
      {totalPages > 1 && (
        <View style={styles.paginator}>
          <TouchableOpacity
            disabled={page === 1}
            onPress={() => setPage((p) => p - 1)}
          >
            <Ionicons
              name="chevron-back-circle"
              size={28}
              color={page === 1 ? "#ccc" : "#2ecc71"}
            />
          </TouchableOpacity>
          <Text style={styles.pageText}>
            {page} / {totalPages}
          </Text>
          <TouchableOpacity
            disabled={page === totalPages}
            onPress={() => setPage((p) => p + 1)}
          >
            <Ionicons
              name="chevron-forward-circle"
              size={28}
              color={page === totalPages ? "#ccc" : "#2ecc71"}
            />
          </TouchableOpacity>
        </View>
      )}

      {/* Floating Add Button */}
      <AddButton route="/screens/ExpenceForm" />
    </View>
  );
}

const styles = StyleSheet.create({
  container: { flex: 1, backgroundColor: "#fff", padding: 16 },
  selectorRow: {
    flexDirection: "row",
    alignItems: "center",
    justifyContent: "space-between",
    backgroundColor: "#f9f9f9",
    paddingVertical: 10,
    paddingHorizontal: 16,
    borderRadius: 12,
    marginBottom: 12,
    shadowColor: "#000",
    shadowOpacity: 0.1,
    shadowOffset: { width: 0, height: 2 },
    shadowRadius: 3,
    elevation: 3,
  },
  selectorText: { fontSize: 18, fontWeight: "600", color: "#333" },
  tableHeader: {
    flexDirection: "row",
    justifyContent: "space-between",
    borderBottomWidth: 1,
    borderBottomColor: "#ccc",
    paddingVertical: 8,
  },
  headerText: {
    flex: 1,
    fontWeight: "700",
    fontSize: 14,
    color: "#333",
    textAlign: "center",
  },
  tableRow: {
    flexDirection: "row",
    justifyContent: "space-between",
    paddingVertical: 10,
    borderBottomWidth: 0.5,
    borderBottomColor: "#eee",
  },
  cell: { flex: 1, fontSize: 14, textAlign: "center", color: "#555" },
  categoryCell: {
    flexDirection: "row",
    alignItems: "center",
    justifyContent: "center",
  },
  editBtn: {
    flex: 0.5,
    alignItems: "center",
    justifyContent: "center",
  },
  paginator: {
    position: "absolute",
    bottom: 20,
    left: 16,
    flexDirection: "row",
    alignItems: "center",
    gap: 8,
  },
  pageText: { fontSize: 14, fontWeight: "500", color: "#333", marginHorizontal: 8 },
});
