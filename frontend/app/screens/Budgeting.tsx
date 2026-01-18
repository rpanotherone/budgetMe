import { useRouter } from "expo-router";
import React, { useState } from "react";
import TableView from "../components/TableView";
import { categoriesData } from "../data/categoriesData";
import { getBudgets } from "../logic/budgetLogic";

export default function Budgeting() {
  const router = useRouter();
  const currentYear = new Date().getFullYear();
  const currentMonth = new Date().getMonth() + 1;

  const [selectedYear] = useState(currentYear);
  const [selectedMonth] = useState(currentMonth);

  const filteredData = getBudgets()
    .filter((item) => item.year === selectedYear && item.month === selectedMonth)
    .sort((a, b) => Number(b.id) - Number(a.id));

  const getCategoryDetails = (id: string) => {
    const c = categoriesData.find((cat) => cat.id === id);
    return c ? { name: c.name, icon: <c.icon /> } : undefined;
  };

  return (
    <div style={{ padding: 20 }}>
      <h2>Budgeting</h2>

      <TableView
        data={filteredData}
        columns={[
          { key: "name", label: "Name" },
          { key: "category", label: "Category" },
          { key: "amount", label: "Amount" },
          { key: "createdOn", label: "Created At" },
        ]}
        getCategoryDetails={getCategoryDetails}
        onEdit={(id) =>
          router.push({ pathname: "/screens/BudgetForm", params: { id } })
        }
      />
    </div>
  );
}
